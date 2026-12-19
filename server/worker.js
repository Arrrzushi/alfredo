// The kitchen server: a small function that keeps the AI key, so that people
// who open Alfredo need none. It also serves the web app from build/web.
//
// It is not an open door to a language model. It knows three jobs, writes the
// instructions itself from the same file the app uses, and limits size and
// speed. Nothing that is sent here is stored.

import ai from '../assets/ai.json'

const MAX_TEXT = 4000
const MAX_TURNS = 12
const MAX_PHOTO = 2_000_000 // characters of base64, about 1.5 MB
const MAX_BODY = 2_400_000
const PER_MINUTE = 6

const GEMINI = 'https://generativelanguage.googleapis.com/v1beta/models/'

/** The models to try, in order: whichever have a key. */
function models(env) {
  const out = []
  if (env.GEMINI_API_KEY) out.push({ kind: 'gemini', key: env.GEMINI_API_KEY, model: env.GEMINI_MODEL || 'gemini-3.5-flash-lite', photos: true })
  if (env.GROQ_API_KEY) out.push({ kind: 'openai', key: env.GROQ_API_KEY, base: 'https://api.groq.com/openai/v1', model: env.GROQ_MODEL || 'openai/gpt-oss-120b', photos: false })
  if (env.OPENROUTER_API_KEY) out.push({ kind: 'openai', key: env.OPENROUTER_API_KEY, base: 'https://openrouter.ai/api/v1', model: env.OPENROUTER_MODEL || 'openrouter/free', photos: true })
  return out
}

const inShape = (system, schema) => `${system}\n\nAnswer with JSON only, in this shape:\n${JSON.stringify(schema)}`

async function askGemini(m, job, strict) {
  const config = { temperature: job.warmth, maxOutputTokens: job.maxTokens }
  if (job.schema) config.responseMimeType = 'application/json'
  if (job.schema && strict) config.responseJsonSchema = job.schema
  const res = await fetch(`${GEMINI}${encodeURIComponent(m.model)}:generateContent`, {
    method: 'POST',
    headers: { 'content-type': 'application/json', 'x-goog-api-key': m.key },
    body: JSON.stringify({
      systemInstruction: { parts: [{ text: job.schema && !strict ? inShape(job.system, job.schema) : job.system }] },
      contents: job.turns.map((t) => ({
        role: t.mine ? 'user' : 'model',
        parts: [...(t.photo ? [{ inlineData: { mimeType: 'image/jpeg', data: t.photo } }] : []), { text: t.text }],
      })),
      generationConfig: config,
    }),
  })
  if (!res.ok) return { status: res.status }
  const json = await res.json()
  const parts = json?.candidates?.[0]?.content?.parts ?? []
  return { status: 200, text: parts.filter((p) => !p.thought).map((p) => p.text ?? '').join('').trim() }
}

async function askOpenAi(m, job, strict) {
  const body = {
    model: m.model,
    temperature: job.warmth,
    max_tokens: job.maxTokens,
    messages: [
      { role: 'system', content: job.schema && !strict ? inShape(job.system, job.schema) : job.system },
      ...job.turns.map((t) => ({
        role: t.mine ? 'user' : 'assistant',
        content: t.photo
          ? [{ type: 'text', text: t.text }, { type: 'image_url', image_url: { url: `data:image/jpeg;base64,${t.photo}` } }]
          : t.text,
      })),
    ],
  }
  if (job.schema) {
    body.response_format = strict
      ? { type: 'json_schema', json_schema: { name: job.task, strict: true, schema: job.schema } }
      : { type: 'json_object' }
  }
  const res = await fetch(`${m.base}/chat/completions`, {
    method: 'POST',
    headers: { 'content-type': 'application/json', authorization: `Bearer ${m.key}` },
    body: JSON.stringify(body),
  })
  if (!res.ok) return { status: res.status }
  const json = await res.json()
  return { status: 200, text: (json?.choices?.[0]?.message?.content ?? '').trim() }
}

/** Checks what came in and turns it into a job, or says what is wrong with it. */
export function readJob(input) {
  if (!input || typeof input !== 'object') return { error: 'Send JSON.' }
  if (!Object.hasOwn(ai, input.task)) return { error: 'Unknown task.' }
  const known = ai[input.task]
  if (!Array.isArray(input.turns) || input.turns.length < 1 || input.turns.length > MAX_TURNS) return { error: 'Send 1 to 12 turns.' }
  const turns = []
  for (const t of input.turns) {
    if (typeof t?.text !== 'string' || t.text.length > (t.mine === false ? 6000 : MAX_TEXT)) return { error: 'Text is missing or too long.' }
    if (t.photo !== undefined && (typeof t.photo !== 'string' || t.photo.length > MAX_PHOTO || !/^[A-Za-z0-9+/=]+$/.test(t.photo))) return { error: 'That photo cannot be used.' }
    turns.push({ mine: t.mine !== false, text: t.text, photo: t.photo })
  }
  let system = known.system
  if (input.task === 'talk') {
    if (typeof input.kitchen !== 'string' || input.kitchen.length > MAX_TEXT) return { error: 'The kitchen is missing or too long.' }
    system += `\n\nKitchen right now:\n${input.kitchen}`
  }
  return { job: { task: input.task, system, schema: known.schema, maxTokens: known.maxTokens, warmth: input.task === 'photo' ? 0 : 0.5, turns } }
}

// A second fence that needs no setup. Each copy of the worker counts for
// itself, so the rate limit binding in wrangler.toml is the one to rely on.
const seen = new Map()
function tooFast(who, now) {
  const since = now - 60_000
  const times = (seen.get(who) ?? []).filter((t) => t > since)
  times.push(now)
  seen.set(who, times)
  if (seen.size > 5000) for (const [k, v] of seen) if (v[v.length - 1] < since) seen.delete(k)
  return times.length > PER_MINUTE
}

const reply = (status, body, origin) =>
  new Response(JSON.stringify(body), {
    status,
    headers: {
      'content-type': 'application/json',
      'cache-control': 'no-store',
      ...(origin ? { 'access-control-allow-origin': origin, vary: 'origin' } : {}),
    },
  })

/** The app itself, and any address listed in ALLOWED_ORIGINS. */
function allowed(request, env) {
  const origin = request.headers.get('origin')
  if (!origin) return { ok: true, origin: null } // The phone app sends none.
  if (origin === new URL(request.url).origin) return { ok: true, origin }
  const list = (env.ALLOWED_ORIGINS ?? '').split(',').map((s) => s.trim()).filter(Boolean)
  return { ok: list.includes(origin), origin }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url)
    if (url.pathname !== '/api/ask') return env.ASSETS ? env.ASSETS.fetch(request) : new Response('Not found', { status: 404 })

    const { ok, origin } = allowed(request, env)
    if (!ok) return reply(403, { error: 'This address is not on the list.' })
    if (request.method === 'OPTIONS') {
      return new Response(null, {
        status: 204,
        headers: { 'access-control-allow-origin': origin ?? '', 'access-control-allow-methods': 'POST', 'access-control-allow-headers': 'content-type', 'access-control-max-age': '86400', vary: 'origin' },
      })
    }
    if (request.method !== 'POST') return reply(405, { error: 'Use POST.' }, origin)

    const who = request.headers.get('cf-connecting-ip') ?? 'unknown'
    if (tooFast(who, Date.now())) return reply(429, { error: 'Slow down a little.' }, origin)
    if (env.ASK_LIMIT) {
      const { success } = await env.ASK_LIMIT.limit({ key: who })
      if (!success) return reply(429, { error: 'Slow down a little.' }, origin)
    }

    const text = await request.text()
    if (text.length > MAX_BODY) return reply(413, { error: 'Too much at once.' }, origin)
    let input
    try {
      input = JSON.parse(text)
    } catch {
      return reply(400, { error: 'Send JSON.' }, origin)
    }
    const { job, error } = readJob(input)
    if (error) return reply(400, { error }, origin)

    const photo = job.turns.some((t) => t.photo)
    const tries = models(env).filter((m) => m.photos || !photo)
    if (tries.length === 0) return reply(503, { error: 'No key is set on this server.' }, origin)
    let last = 502
    for (const m of tries) {
      const ask = m.kind === 'gemini' ? askGemini : askOpenAi
      try {
        let out = await ask(m, job, true)
        if (job.schema && [400, 404, 422].includes(out.status)) out = await ask(m, job, false)
        if (out.status === 200 && out.text) return reply(200, { text: out.text }, origin)
        last = out.status === 429 || out.status === 402 ? 429 : 502
      } catch {
        last = 502
      }
    }
    // The reason stays here. It could say something about the key.
    return reply(last, { error: last === 429 ? 'The free limit is used up for now.' : 'No model answered.' }, origin)
  },
}
