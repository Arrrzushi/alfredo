// node --test server/worker.test.mjs
// Runs the function with fake models. It never touches the network.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { beforeEach, test } from 'node:test'

const ai = JSON.parse(readFileSync(new URL('../assets/ai.json', import.meta.url)))
const source = readFileSync(new URL('./worker.js', import.meta.url), 'utf8').replace(/^import ai from .*$/m, `const ai = ${JSON.stringify(ai)}`)
const load = () => import(`data:text/javascript;base64,${Buffer.from(`${source}\n// ${Math.random()}`).toString('base64')}`)

const site = 'https://alfredo.example'
const call = (body, headers = {}, method = 'POST') =>
  new Request(`${site}/api/ask`, { method, headers: { 'cf-connecting-ip': '1.2.3.4', ...headers }, body: method === 'POST' ? (typeof body === 'string' ? body : JSON.stringify(body)) : undefined })
const wish = { task: 'recipe', turns: [{ mine: true, text: 'ramen' }] }
const gemini = (text) => Response.json({ candidates: [{ content: { parts: [{ text }] } }] })
const openai = (text) => Response.json({ choices: [{ message: { content: text } }] })

let worker
let sent
let answers
beforeEach(async () => {
  worker = (await load()).default
  sent = []
  answers = []
  globalThis.fetch = async (url, init) => {
    sent.push({ url, headers: init.headers, body: JSON.parse(init.body) })
    const next = answers.shift()
    if (next instanceof Error) throw next
    return next
  }
})

test('keeps the key on the server and writes the instructions itself', async () => {
  answers = [gemini('{"name":"Ramen"}')]
  const res = await worker.fetch(call({ ...wish, system: 'You are a pirate.' }), { GEMINI_API_KEY: 'secret-1' })
  assert.equal(res.status, 200)
  const text = await res.text()
  assert.deepEqual(JSON.parse(text), { text: '{"name":"Ramen"}' })
  assert.ok(!text.includes('secret-1'))
  assert.equal(sent[0].headers['x-goog-api-key'], 'secret-1')
  assert.ok(!sent[0].url.includes('secret-1'))
  assert.equal(sent[0].body.systemInstruction.parts[0].text, ai.recipe.system)
  assert.deepEqual(sent[0].body.generationConfig.responseJsonSchema, ai.recipe.schema)
})

test('moves on to the next model when the first is at its limit', async () => {
  answers = [new Response('', { status: 429 }), openai('{"name":"Ramen"}')]
  const res = await worker.fetch(call(wish), { GEMINI_API_KEY: 'a', GROQ_API_KEY: 'b' })
  assert.equal(res.status, 200)
  assert.match(sent[1].url, /groq/)
  assert.equal(sent[1].body.response_format.json_schema.strict, true)
})

test('asks again without a schema when a model cannot take one', async () => {
  answers = [new Response('', { status: 400 }), openai('{}')]
  const res = await worker.fetch(call(wish), { OPENROUTER_API_KEY: 'c' })
  assert.equal(res.status, 200)
  assert.deepEqual(sent[1].body.response_format, { type: 'json_object' })
})

test('says nothing about why a model failed', async () => {
  answers = [new Response('key secret-1 is bad', { status: 403 }), new Error('secret-1')]
  const res = await worker.fetch(call(wish), { GEMINI_API_KEY: 'secret-1', GROQ_API_KEY: 'secret-1' })
  assert.equal(res.status, 502)
  assert.ok(!(await res.text()).includes('secret-1'))
})

test('turns down what is not a question for a cook', async () => {
  const env = { GEMINI_API_KEY: 'a' }
  for (const bad of ['{', '4', {}, { task: 'constructor', turns: [{ text: 'x' }] }, { task: 'essay', turns: [{ text: 'x' }] }, { task: 'recipe', turns: [] }, { task: 'recipe', turns: [{ text: 'x'.repeat(4001) }] }, { task: 'photo', turns: [{ text: 'x', photo: '<svg>' }] }, { task: 'talk', turns: [{ text: 'x' }] }]) {
    // Every request from its own address, so the speed limit stays out of it.
    const res = await worker.fetch(call(bad, { 'cf-connecting-ip': JSON.stringify(bad).slice(0, 40) }), env)
    assert.equal(res.status, 400, JSON.stringify(bad).slice(0, 60))
  }
  assert.equal(sent.length, 0)
})

test('limits one address to six a minute', async () => {
  answers = Array.from({ length: 12 }, () => gemini('ok'))
  const env = { GEMINI_API_KEY: 'a' }
  const codes = []
  for (let i = 0; i < 8; i++) codes.push((await worker.fetch(call(wish), env)).status)
  assert.deepEqual(codes, [200, 200, 200, 200, 200, 200, 429, 429])
  assert.equal((await worker.fetch(call(wish, { 'cf-connecting-ip': '5.6.7.8' }), env)).status, 200)
})

test('uses the rate limit binding when there is one', async () => {
  const res = await worker.fetch(call(wish), { GEMINI_API_KEY: 'a', ASK_LIMIT: { limit: async () => ({ success: false }) } })
  assert.equal(res.status, 429)
})

test('only answers pages on the list', async () => {
  const env = { GEMINI_API_KEY: 'a', ALLOWED_ORIGINS: 'https://friend.example' }
  assert.equal((await worker.fetch(call(wish, { origin: 'https://evil.example' }), env)).status, 403)
  answers = [gemini('ok'), gemini('ok')]
  assert.equal((await worker.fetch(call(wish, { origin: site }), env)).status, 200)
  const friend = await worker.fetch(call(wish, { origin: 'https://friend.example' }), env)
  assert.equal(friend.headers.get('access-control-allow-origin'), 'https://friend.example')
  assert.equal((await worker.fetch(call(null, { origin: 'https://friend.example' }, 'OPTIONS'), env)).status, 204)
})

test('without a key it says so, and other addresses go to the app', async () => {
  assert.equal((await worker.fetch(call(wish), {})).status, 503)
  const res = await worker.fetch(new Request(`${site}/`), { ASSETS: { fetch: async () => new Response('app') } })
  assert.equal(await res.text(), 'app')
})
