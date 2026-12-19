import '../engine/dish.dart';

const _f = Place.fridge;
const _z = Place.freezer;

/// Every ingredient the library uses. Ids are stable: they are what gets saved.
const _all = <Ingredient>[
  // ---- Vegetables and herbs
  Ingredient('onion', 'Onions', '', Aisle.vegetables, shelfDays: 21, each: 150, hindi: 'प्याज़', aliases: ['onion', 'yellow onion', 'white onion', 'pyaz', 'pyaaz', 'kanda', 'shallot']),
  Ingredient('red_onion', 'Red onions', '', Aisle.vegetables, shelfDays: 21, each: 140, aliases: ['red onion']),
  Ingredient('scallion', 'Spring onions', '', Aisle.vegetables, place: _f, shelfDays: 7, each: 15, aliases: ['spring onion', 'scallion', 'green onion']),
  Ingredient('leek', 'Leeks', '', Aisle.vegetables, place: _f, shelfDays: 10, each: 200, aliases: ['leek']),
  Ingredient('tomato', 'Tomatoes', '', Aisle.vegetables, shelfDays: 7, each: 110, hindi: 'टमाटर', aliases: ['tomato', 'tamatar']),
  Ingredient('cherry_tomato', 'Cherry tomatoes', 'g', Aisle.vegetables, shelfDays: 7, each: 15, aliases: ['cherry tomato', 'grape tomato']),
  Ingredient('potato', 'Potatoes', '', Aisle.vegetables, shelfDays: 21, each: 170, hindi: 'आलू', aliases: ['potato', 'aloo', 'batata']),
  Ingredient('sweet_potato', 'Sweet potatoes', '', Aisle.vegetables, shelfDays: 21, each: 250, aliases: ['sweet potato', 'shakarkandi']),
  Ingredient('carrot', 'Carrots', '', Aisle.vegetables, place: _f, shelfDays: 21, each: 80, hindi: 'गाजर', aliases: ['carrot', 'gajar']),
  Ingredient('celery', 'Celery sticks', '', Aisle.vegetables, place: _f, shelfDays: 14, each: 50, aliases: ['celery', 'celery stick', 'celery stalk']),
  Ingredient('cauliflower', 'Cauliflower', 'g', Aisle.vegetables, place: _f, shelfDays: 6, each: 700, hindi: 'फूलगोभी', aliases: ['gobi', 'gobhi', 'phool gobi']),
  Ingredient('broccoli', 'Broccoli', 'g', Aisle.vegetables, place: _f, shelfDays: 5, each: 350),
  Ingredient('cabbage', 'Cabbage', 'g', Aisle.vegetables, place: _f, shelfDays: 21, each: 900, hindi: 'पत्तागोभी', aliases: ['patta gobhi', 'white cabbage', 'napa cabbage', 'chinese cabbage']),
  Ingredient('bok_choy', 'Pak choi', 'g', Aisle.vegetables, place: _f, shelfDays: 4, each: 120, aliases: ['bok choy', 'pak choy', 'chinese greens', 'chinese broccoli']),
  Ingredient('okra', 'Okra', 'g', Aisle.vegetables, place: _f, shelfDays: 4, hindi: 'भिंडी', aliases: ['bhindi', 'ladyfinger', 'lady finger']),
  Ingredient('spinach', 'Spinach', 'g', Aisle.vegetables, place: _f, shelfDays: 3, each: 250, hindi: 'पालक', aliases: ['palak', 'leaf vegetable', 'baby spinach']),
  Ingredient('lettuce', 'Lettuce', 'g', Aisle.vegetables, place: _f, shelfDays: 5, each: 300, aliases: ['romaine', 'salad leaves', 'iceberg', 'salad', 'rocket']),
  Ingredient('cucumber', 'Cucumbers', '', Aisle.vegetables, place: _f, shelfDays: 7, each: 250, hindi: 'खीरा', aliases: ['cucumber', 'kheera', 'kakdi']),
  Ingredient('pepper', 'Peppers', '', Aisle.vegetables, place: _f, shelfDays: 10, each: 150, hindi: 'शिमला मिर्च', aliases: ['bell pepper', 'red pepper', 'green pepper', 'capsicum', 'shimla mirch', 'sweet pepper']),
  Ingredient('aubergine', 'Aubergines', '', Aisle.vegetables, place: _f, shelfDays: 6, each: 280, hindi: 'बैंगन', aliases: ['aubergine', 'eggplant', 'baingan', 'brinjal']),
  Ingredient('courgette', 'Courgettes', '', Aisle.vegetables, place: _f, shelfDays: 6, each: 200, aliases: ['courgette', 'zucchini']),
  Ingredient('mushroom', 'Mushrooms', 'g', Aisle.vegetables, place: _f, shelfDays: 5, each: 18, aliases: ['mushroom', 'button mushroom', 'shiitake']),
  Ingredient('pumpkin', 'Pumpkin', 'g', Aisle.vegetables, shelfDays: 30, each: 1000, aliases: ['squash', 'butternut', 'butternut squash', 'kaddu']),
  Ingredient('green_beans', 'Green beans', 'g', Aisle.vegetables, place: _f, shelfDays: 6, aliases: ['french beans', 'long beans']),
  Ingredient('bean_sprouts', 'Bean sprouts', 'g', Aisle.vegetables, place: _f, shelfDays: 2, aliases: ['beansprouts', 'mung sprouts', 'sprouts']),
  Ingredient('ginger', 'Ginger', 'g', Aisle.vegetables, place: _f, shelfDays: 21, each: 40, hindi: 'अदरक', aliases: ['adrak']),
  Ingredient('garlic', 'Garlic cloves', '', Aisle.vegetables, shelfDays: 30, each: 4, hindi: 'लहसुन', aliases: ['garlic', 'garlic clove', 'lehsun', 'lasun']),
  Ingredient('green_chilli', 'Green chillies', '', Aisle.vegetables, place: _f, shelfDays: 10, each: 6, hindi: 'हरी मिर्च', aliases: ['green chilli', 'green chili', 'hari mirch', 'chili pepper', 'fresh chilli', 'red chilli', 'jalapeno', 'bird eye chilli']),
  Ingredient('coriander', 'Fresh coriander', 'g', Aisle.vegetables, place: _f, shelfDays: 5, each: 40, hindi: 'हरा धनिया', aliases: ['coriander', 'cilantro', 'dhania', 'hara dhania']),
  Ingredient('parsley', 'Parsley', 'g', Aisle.vegetables, place: _f, shelfDays: 6, each: 40),
  Ingredient('basil', 'Basil', 'g', Aisle.vegetables, shelfDays: 4, each: 25, aliases: ['thai basil', 'holy basil', 'tulsi']),
  Ingredient('mint', 'Mint', 'g', Aisle.vegetables, place: _f, shelfDays: 5, each: 25, aliases: ['pudina']),
  Ingredient('rosemary', 'Rosemary', 'g', Aisle.vegetables, place: _f, shelfDays: 10, each: 10, aliases: ['thyme']),
  // ---- Fruit
  Ingredient('lemon', 'Lemons', '', Aisle.fruit, shelfDays: 14, each: 90, hindi: 'नींबू', aliases: ['lemon', 'nimbu', 'citrus']),
  Ingredient('lime', 'Limes', '', Aisle.fruit, shelfDays: 14, each: 65, aliases: ['lime']),
  Ingredient('avocado', 'Avocados', '', Aisle.fruit, shelfDays: 3, each: 200, aliases: ['avocado']),
  Ingredient('banana', 'Bananas', '', Aisle.fruit, shelfDays: 4, each: 120, hindi: 'केला', aliases: ['banana', 'kela']),
  Ingredient('apple', 'Apples', '', Aisle.fruit, place: _f, shelfDays: 21, each: 180, aliases: ['apple', 'seb']),
  Ingredient('berries', 'Berries', 'g', Aisle.fruit, place: _f, shelfDays: 2, aliases: ['strawberry', 'strawberries', 'blueberry', 'blueberries', 'raspberry', 'raspberries', 'berry']),
  Ingredient('mango', 'Mangoes', '', Aisle.fruit, shelfDays: 4, each: 300, hindi: 'आम', aliases: ['mango', 'aam']),
  // ---- Dairy and eggs
  Ingredient('egg', 'Eggs', '', Aisle.dairy, place: _f, shelfDays: 21, each: 55, contains: {Holds.egg}, hindi: 'अंडे', aliases: ['egg', 'anda']),
  Ingredient('milk', 'Milk', 'ml', Aisle.dairy, place: _f, shelfDays: 5, contains: {Holds.dairy}, hindi: 'दूध', aliases: ['doodh']),
  Ingredient('curd', 'Plain yoghurt', 'g', Aisle.dairy, place: _f, shelfDays: 7, contains: {Holds.dairy}, hindi: 'दही', aliases: ['dahi', 'curd', 'yogurt', 'yoghurt', 'greek yoghurt', 'greek yogurt']),
  Ingredient('paneer', 'Paneer', 'g', Aisle.dairy, place: _f, shelfDays: 5, contains: {Holds.dairy}, hindi: 'पनीर', aliases: ['cottage cheese']),
  Ingredient('cream', 'Fresh cream', 'ml', Aisle.dairy, place: _f, shelfDays: 5, contains: {Holds.dairy}, aliases: ['cream', 'malai', 'double cream', 'heavy cream', 'sour cream']),
  Ingredient('butter', 'Butter', 'g', Aisle.dairy, place: _f, shelfDays: 45, contains: {Holds.dairy}, hindi: 'मक्खन', aliases: ['makhan']),
  Ingredient('cheddar', 'Cheddar', 'g', Aisle.dairy, place: _f, shelfDays: 30, contains: {Holds.dairy}, aliases: ['cheese', 'grated cheese', 'cheese slices']),
  Ingredient('mozzarella', 'Mozzarella', 'g', Aisle.dairy, place: _f, shelfDays: 8, contains: {Holds.dairy}),
  Ingredient('parmesan', 'Parmesan', 'g', Aisle.dairy, place: _f, shelfDays: 60, contains: {Holds.dairy}, aliases: ['parmigiano', 'pecorino', 'grana padano']),
  Ingredient('feta', 'Feta', 'g', Aisle.dairy, place: _f, shelfDays: 14, contains: {Holds.dairy}),
  Ingredient('ricotta', 'Ricotta', 'g', Aisle.dairy, place: _f, shelfDays: 5, contains: {Holds.dairy}),
  Ingredient('ghee', 'Ghee', 'tbsp', Aisle.dairy, basic: true, contains: {Holds.dairy}, hindi: 'घी', aliases: ['clarified butter']),
  // ---- Meat, fish and tofu
  Ingredient('chicken', 'Boneless chicken thighs', 'g', Aisle.meat, place: _f, shelfDays: 2, each: 120, contains: {Holds.poultry}, aliases: ['chicken', 'chicken breast', 'chicken thigh', 'murgh']),
  Ingredient('whole_chicken', 'Whole chicken', 'g', Aisle.meat, place: _f, shelfDays: 2, each: 1500, contains: {Holds.poultry}, aliases: ['roasting chicken']),
  Ingredient('beef_mince', 'Minced beef', 'g', Aisle.meat, place: _f, shelfDays: 1, contains: {Holds.beef, Holds.mince}, aliases: ['ground beef', 'mince', 'beef mince', 'minced meat']),
  Ingredient('pork_mince', 'Minced pork', 'g', Aisle.meat, place: _f, shelfDays: 1, contains: {Holds.pork, Holds.mince}, aliases: ['ground pork', 'pork mince']),
  Ingredient('steak', 'Steak', 'g', Aisle.meat, place: _f, shelfDays: 3, each: 200, contains: {Holds.beef}, aliases: ['sirloin', 'ribeye', 'beef', 'beef strips']),
  Ingredient('lamb', 'Diced lamb', 'g', Aisle.meat, place: _f, shelfDays: 2, contains: {Holds.lamb}, aliases: ['lamb', 'mutton', 'gosht']),
  Ingredient('bacon', 'Bacon', 'g', Aisle.meat, place: _f, shelfDays: 7, each: 25, contains: {Holds.pork}, aliases: ['pancetta', 'guanciale', 'streaky bacon']),
  Ingredient('sausage', 'Sausages', '', Aisle.meat, place: _f, shelfDays: 3, each: 60, contains: {Holds.pork, Holds.mince, Holds.gluten}, aliases: ['sausage', 'bratwurst']),
  Ingredient('salmon', 'Salmon fillets', 'g', Aisle.meat, place: _f, shelfDays: 1, each: 140, contains: {Holds.fish}, aliases: ['salmon', 'salmon fillet']),
  Ingredient('white_fish', 'White fish fillets', 'g', Aisle.meat, place: _f, shelfDays: 1, each: 140, contains: {Holds.fish}, aliases: ['cod', 'haddock', 'basa', 'fish', 'fish fillet', 'tilapia', 'pomfret']),
  Ingredient('prawns', 'Prawns', 'g', Aisle.meat, place: _f, shelfDays: 1, each: 15, contains: {Holds.shellfish}, aliases: ['shrimp', 'jhinga', 'prawn']),
  Ingredient('tuna', 'Tinned tuna', 'g', Aisle.jars, each: 110, contains: {Holds.fish}, aliases: ['tuna', 'canned tuna']),
  Ingredient('tofu', 'Firm tofu', 'g', Aisle.meat, place: _f, shelfDays: 7, each: 350, contains: {Holds.soy}, aliases: ['tofu', 'bean curd']),
  // ---- Beans and lentils
  Ingredient('toor_dal', 'Toor dal', 'g', Aisle.dals, density: .85, hindi: 'अरहर दाल', aliases: ['arhar dal', 'tur dal', 'pigeon pea', 'dal']),
  Ingredient('red_lentils', 'Red lentils', 'g', Aisle.dals, density: .85, hindi: 'मसूर दाल', aliases: ['masoor dal', 'lentil', 'lentils']),
  Ingredient('rajma', 'Dried kidney beans', 'g', Aisle.dals, density: .8, hindi: 'राजमा', aliases: ['rajma', 'kidney beans dry']),
  Ingredient('chickpeas', 'Tinned chickpeas', 'g', Aisle.dals, each: 240, hindi: 'छोले', aliases: ['chickpea', 'chickpeas', 'garbanzo', 'chole', 'kabuli chana']),
  Ingredient('black_beans', 'Tinned black beans', 'g', Aisle.dals, each: 240, aliases: ['black beans', 'black bean', 'kidney beans', 'kidney bean', 'pinto beans', 'bean']),
  Ingredient('white_beans', 'Tinned white beans', 'g', Aisle.dals, each: 240, aliases: ['white beans', 'baked beans', 'cannellini', 'haricot', 'butter beans']),
  Ingredient('besan', 'Gram flour', 'g', Aisle.dals, density: .45, hindi: 'बेसन', aliases: ['besan', 'chickpea flour']),
  // ---- Grains, pasta and bread
  Ingredient('rice', 'Basmati rice', 'g', Aisle.grains, density: .8, hindi: 'चावल', aliases: ['rice', 'chawal', 'basmati', 'long grain rice', 'jasmine rice']),
  Ingredient('short_rice', 'Short grain rice', 'g', Aisle.grains, density: .85, aliases: ['sushi rice', 'japanese rice', 'sticky rice']),
  Ingredient('risotto_rice', 'Risotto rice', 'g', Aisle.grains, density: .85, aliases: ['arborio', 'carnaroli']),
  Ingredient('poha', 'Flattened rice', 'g', Aisle.grains, density: .35, hindi: 'पोहा', aliases: ['poha', 'beaten rice', 'chivda']),
  Ingredient('atta', 'Wholewheat flour', 'g', Aisle.grains, density: .55, contains: {Holds.gluten}, hindi: 'आटा', aliases: ['atta', 'wheat flour', 'whole wheat flour']),
  Ingredient('flour', 'Plain flour', 'g', Aisle.grains, density: .55, contains: {Holds.gluten}, hindi: 'मैदा', aliases: ['maida', 'all purpose flour', 'white flour', 'bread flour']),
  Ingredient('sooji', 'Semolina', 'g', Aisle.grains, density: .7, contains: {Holds.gluten}, hindi: 'सूजी', aliases: ['sooji', 'rava', 'suji']),
  Ingredient('oats', 'Oats', 'g', Aisle.grains, density: .4, contains: {Holds.gluten}, aliases: ['oat', 'rolled oats', 'porridge']),
  Ingredient('couscous', 'Couscous', 'g', Aisle.grains, density: .7, contains: {Holds.gluten}, aliases: ['bulgur', 'bulgur wheat']),
  Ingredient('spaghetti', 'Spaghetti', 'g', Aisle.grains, contains: {Holds.gluten}, aliases: ['linguine', 'tagliatelle', 'fettuccine']),
  Ingredient('penne', 'Short pasta', 'g', Aisle.grains, contains: {Holds.gluten}, aliases: ['penne', 'pasta', 'macaroni', 'fusilli', 'rigatoni', 'elbow pasta']),
  Ingredient('lasagne_sheets', 'Lasagne sheets', 'g', Aisle.grains, each: 20, contains: {Holds.gluten}, aliases: ['lasagne', 'lasagna']),
  Ingredient('noodles', 'Wheat noodles', 'g', Aisle.grains, contains: {Holds.gluten}, aliases: ['ramen noodles', 'udon', 'egg noodles', 'hakka noodles', 'noodle', 'soba']),
  Ingredient('rice_noodles', 'Rice noodles', 'g', Aisle.grains, aliases: ['pad thai noodles', 'pho noodles', 'vermicelli', 'glass noodles']),
  Ingredient('bread', 'Slices of bread', '', Aisle.grains, shelfDays: 5, each: 35, contains: {Holds.gluten}, hindi: 'ब्रेड', aliases: ['bread', 'slice of bread', 'toast', 'sourdough', 'loaf']),
  Ingredient('buns', 'Burger buns', '', Aisle.grains, shelfDays: 4, each: 60, contains: {Holds.gluten}, aliases: ['burger bun', 'bun', 'pav', 'rolls']),
  Ingredient('pita', 'Pita breads', '', Aisle.grains, shelfDays: 5, each: 60, contains: {Holds.gluten}, aliases: ['pita', 'pitta', 'pita bread', 'flatbread']),
  Ingredient('tortilla', 'Corn tortillas', '', Aisle.grains, shelfDays: 14, each: 25, aliases: ['tortilla', 'corn tortilla', 'taco shell', 'taco shells']),
  Ingredient('flour_tortilla', 'Flour tortillas', '', Aisle.grains, shelfDays: 14, each: 60, contains: {Holds.gluten}, aliases: ['flour tortilla', 'wrap', 'wraps']),
  Ingredient('breadcrumbs', 'Breadcrumbs', 'g', Aisle.grains, density: .45, contains: {Holds.gluten}, aliases: ['panko', 'breadcrumb']),
  Ingredient('dumpling_wrappers', 'Dumpling wrappers', '', Aisle.grains, place: _z, shelfDays: 60, each: 8, contains: {Holds.gluten}, aliases: ['gyoza wrappers', 'wonton wrappers', 'dumpling wrapper']),
  Ingredient('puff_pastry', 'Puff pastry', 'g', Aisle.grains, place: _z, shelfDays: 90, contains: {Holds.gluten, Holds.dairy}, aliases: ['pastry']),
  Ingredient('sugar', 'Sugar', 'g', Aisle.grains, density: .85, hindi: 'चीनी', aliases: ['cheeni', 'shakkar', 'brown sugar', 'caster sugar']),
  Ingredient('icing_sugar', 'Icing sugar', 'g', Aisle.grains, density: .55, aliases: ['powdered sugar']),
  Ingredient('cocoa', 'Cocoa powder', 'g', Aisle.grains, density: .5, aliases: ['cocoa']),
  Ingredient('chocolate', 'Dark chocolate', 'g', Aisle.grains, contains: {Holds.dairy}, aliases: ['chocolate', 'chocolate chips']),
  Ingredient('ladyfingers', 'Sponge fingers', '', Aisle.grains, each: 8, contains: {Holds.gluten, Holds.egg}, aliases: ['savoiardi', 'sponge finger']),
  Ingredient('cashew', 'Cashews', 'g', Aisle.grains, density: .55, contains: {Holds.nuts}, hindi: 'काजू', aliases: ['cashew', 'kaju', 'nut', 'nuts']),
  Ingredient('almond', 'Almonds', 'g', Aisle.grains, density: .6, contains: {Holds.nuts}, hindi: 'बादाम', aliases: ['almond', 'badam', 'ground almonds']),
  Ingredient('peanut', 'Peanuts', 'g', Aisle.grains, density: .6, contains: {Holds.peanut}, hindi: 'मूंगफली', aliases: ['peanut', 'moongphali']),
  Ingredient('raisin', 'Raisins', 'g', Aisle.grains, density: .65, hindi: 'किशमिश', aliases: ['raisin', 'kishmish']),
  // ---- Jars, tins and sauces
  Ingredient('tinned_tomato', 'Tinned tomatoes', 'g', Aisle.jars, each: 400, aliases: ['tinned tomato', 'chopped tomatoes', 'canned tomatoes', 'crushed tomatoes', 'passata', 'can of tomatoes']),
  Ingredient('coconut_milk', 'Coconut milk', 'ml', Aisle.jars, each: 400, hindi: 'नारियल दूध', aliases: ['coconut cream']),
  Ingredient('peas', 'Frozen peas', 'g', Aisle.vegetables, place: _z, shelfDays: 240, hindi: 'मटर', aliases: ['peas', 'green peas', 'matar']),
  Ingredient('corn', 'Sweetcorn', 'g', Aisle.jars, each: 200, aliases: ['sweetcorn', 'corn', 'corn kernels', 'makai']),
  Ingredient('olives', 'Olives', 'g', Aisle.jars, place: _f, shelfDays: 30, aliases: ['olive']),
  Ingredient('kimchi', 'Kimchi', 'g', Aisle.jars, place: _f, shelfDays: 60, contains: {Holds.fish}),
  Ingredient('soy_sauce', 'Soy sauce', 'tbsp', Aisle.jars, basic: true, contains: {Holds.soy, Holds.gluten}, aliases: ['tamari', 'dark soy', 'light soy']),
  Ingredient('fish_sauce', 'Fish sauce', 'tbsp', Aisle.jars, basic: true, contains: {Holds.fish}),
  Ingredient('miso', 'Miso paste', 'tbsp', Aisle.jars, place: _f, shelfDays: 180, basic: true, contains: {Holds.soy}, aliases: ['miso']),
  Ingredient('gochujang', 'Gochujang', 'tbsp', Aisle.jars, place: _f, basic: true, contains: {Holds.soy, Holds.gluten}, aliases: ['korean chilli paste']),
  Ingredient('curry_paste', 'Thai curry paste', 'tbsp', Aisle.jars, place: _f, basic: true, contains: {Holds.shellfish}, aliases: ['green curry paste', 'red curry paste']),
  Ingredient('tahini', 'Tahini', 'tbsp', Aisle.jars, basic: true, contains: {Holds.sesame}),
  Ingredient('tamarind', 'Tamarind paste', 'tbsp', Aisle.jars, basic: true, hindi: 'इमली', aliases: ['tamarind', 'imli']),
  Ingredient('tomato_paste', 'Tomato paste', 'tbsp', Aisle.jars, basic: true, aliases: ['tomato puree']),
  Ingredient('mustard', 'Mustard', 'tsp', Aisle.jars, basic: true, aliases: ['dijon', 'dijon mustard']),
  Ingredient('mayo', 'Mayonnaise', 'tbsp', Aisle.jars, place: _f, basic: true, contains: {Holds.egg}, aliases: ['mayo']),
  Ingredient('vinegar', 'Vinegar', 'tbsp', Aisle.jars, basic: true, aliases: ['rice vinegar', 'cider vinegar', 'wine vinegar', 'sirka']),
  Ingredient('honey', 'Honey', 'tbsp', Aisle.jars, basic: true, contains: {Holds.honey}, hindi: 'शहद', aliases: ['maple syrup', 'shahad']),
  Ingredient('stock', 'Stock cubes', '', Aisle.jars, basic: true, aliases: ['stock cube', 'stock', 'bouillon', 'broth']),
  Ingredient('coffee', 'Ground coffee', 'tbsp', Aisle.jars, basic: true, aliases: ['coffee', 'espresso', 'instant coffee']),
  Ingredient('nori', 'Nori sheets', '', Aisle.jars, basic: true, aliases: ['nori', 'seaweed']),
  // ---- Spices and fats
  Ingredient('oil', 'Oil', 'tbsp', Aisle.spices, basic: true, hindi: 'तेल', aliases: ['cooking oil', 'mustard oil', 'sunflower oil', 'vegetable oil', 'tel']),
  Ingredient('olive_oil', 'Olive oil', 'tbsp', Aisle.spices, basic: true, aliases: ['extra virgin olive oil']),
  Ingredient('sesame_oil', 'Sesame oil', 'tsp', Aisle.spices, basic: true, contains: {Holds.sesame}),
  Ingredient('salt', 'Salt', 'tsp', Aisle.spices, basic: true, hindi: 'नमक', aliases: ['namak', 'sea salt']),
  Ingredient('black_pepper', 'Black pepper', 'tsp', Aisle.spices, basic: true, hindi: 'काली मिर्च', aliases: ['ground pepper', 'kali mirch', 'peppercorns']),
  Ingredient('turmeric', 'Turmeric', 'tsp', Aisle.spices, basic: true, hindi: 'हल्दी', aliases: ['haldi']),
  Ingredient('chilli_powder', 'Red chilli powder', 'tsp', Aisle.spices, basic: true, hindi: 'लाल मिर्च', aliases: ['lal mirch', 'chili powder', 'chilli powder', 'cayenne']),
  Ingredient('chilli_flakes', 'Chilli flakes', 'tsp', Aisle.spices, basic: true, aliases: ['chili flakes', 'red pepper flakes', 'gochugaru']),
  Ingredient('coriander_powder', 'Coriander powder', 'tsp', Aisle.spices, basic: true, hindi: 'धनिया', aliases: ['dhania powder', 'ground coriander']),
  Ingredient('cumin', 'Cumin seeds', 'tsp', Aisle.spices, basic: true, hindi: 'जीरा', aliases: ['cumin', 'jeera', 'zeera', 'ground cumin']),
  Ingredient('mustard_seeds', 'Mustard seeds', 'tsp', Aisle.spices, basic: true, hindi: 'राई', aliases: ['rai', 'sarson']),
  Ingredient('garam_masala', 'Garam masala', 'tsp', Aisle.spices, basic: true, hindi: 'गरम मसाला'),
  Ingredient('amchur', 'Amchur', 'tsp', Aisle.spices, basic: true, hindi: 'अमचूर', aliases: ['dry mango powder', 'mango powder']),
  Ingredient('dry_chilli', 'Dried red chillies', '', Aisle.spices, basic: true, hindi: 'सूखी लाल मिर्च', aliases: ['dried chilli', 'sukhi lal mirch']),
  Ingredient('cardamom', 'Cardamom pods', '', Aisle.spices, basic: true, hindi: 'इलायची', aliases: ['cardamom', 'elaichi']),
  Ingredient('cinnamon', 'Cinnamon', 'tsp', Aisle.spices, basic: true, hindi: 'दालचीनी', aliases: ['dalchini']),
  Ingredient('paprika', 'Smoked paprika', 'tsp', Aisle.spices, basic: true, aliases: ['paprika']),
  Ingredient('oregano', 'Dried oregano', 'tsp', Aisle.spices, basic: true, aliases: ['oregano', 'mixed herbs', 'italian seasoning']),
  Ingredient('sesame', 'Sesame seeds', 'tsp', Aisle.spices, basic: true, contains: {Holds.sesame}, hindi: 'तिल', aliases: ['sesame', 'til']),
  Ingredient('curry_leaves', 'Curry leaves', '', Aisle.spices, place: _f, shelfDays: 10, basic: true, hindi: 'कड़ी पत्ता', aliases: ['curry leaf', 'kadi patta']),
  Ingredient('cornflour', 'Cornflour', 'tbsp', Aisle.spices, basic: true, aliases: ['cornstarch', 'corn starch']),
  Ingredient('baking_powder', 'Baking powder', 'tsp', Aisle.spices, basic: true, aliases: ['baking soda']),
  Ingredient('yeast', 'Dried yeast', 'tsp', Aisle.spices, basic: true, aliases: ['yeast']),
  Ingredient('vanilla', 'Vanilla extract', 'tsp', Aisle.spices, basic: true, aliases: ['vanilla']),
];

/// Everything Alfredo knows by name. Grows when a recipe or the cook brings in
/// something new, see [learnIngredient].
final Map<String, Ingredient> ingredients = {for (final i in _all) i.id: i};

/// The ones that ship with the app.
Iterable<Ingredient> get builtInIngredients => _all;

void learnIngredient(Ingredient i) => ingredients.putIfAbsent(i.id, () => i);

String _norm(String s) => ' ${s.toLowerCase().replaceAll(RegExp(r'[^a-z\u0900-\u097f ]'), ' ').replaceAll(RegExp(' +'), ' ').trim()} ';

/// Finds the ingredient a word refers to: "2 bhindi", "tamatar", "Yogurt".
/// Longer names win, so "dried red chillies" is not "red chilli powder".
Ingredient? matchIngredient(String text) {
  final hay = _norm(text);
  if (hay.trim().isEmpty) return null;
  Ingredient? best;
  var length = 0;
  for (final i in ingredients.values) {
    for (final name in [i.name, if (!i.own) i.id.replaceAll('_', ' '), ?i.hindi, ...i.aliases]) {
      final needle = _norm(name);
      if (needle.trim().isEmpty) continue;
      final stem = needle.trimRight();
      final hit = hay.contains(needle) || hay.contains('${stem}s ') || hay.contains('${stem}es ') ||
          (stem.endsWith('s') && hay.contains('${stem.substring(0, stem.length - 1)} '));
      if (hit && needle.length > length) {
        best = i;
        length = needle.length;
      }
    }
  }
  return best;
}

const _describing = {
  'fresh', 'freshly', 'chopped', 'diced', 'sliced', 'minced', 'grated', 'crushed', 'ground', 'large', 'small', 'medium',
  'ripe', 'raw', 'dried', 'dry', 'cooked', 'frozen', 'boneless', 'skinless', 'organic', 'finely', 'roughly', 'unsalted',
  'salted', 'extra', 'virgin', 'plain', 'whole', 'big', 'baby', 'cold', 'hot', 'warm', 'good', 'free', 'range', 'of', 'the',
  'some', 'peeled', 'cubed', 'shredded', 'toasted', 'roasted', 'softened', 'melted', 'juice', 'zest', 'leaves', 'fillets', 'fillet',
  'mature', 'sharp', 'thick', 'thin', 'cut', 'firm', 'lean', 'fine', 'coarse', 'for', 'serving', 'to', 'taste', 'about',
};
final _known = <String, Ingredient>{};

/// The ingredient that is exactly this one, after taking off words such as
/// "fresh" and "chopped". Strict, because rice flour is not rice and almond
/// milk is not milk.
Ingredient? exactIngredient(String name) {
  if (_known.length < _all.length) {
    for (final i in _all) {
      for (final n in [i.name, i.id.replaceAll('_', ' '), ?i.hindi, ...i.aliases]) {
        _known.putIfAbsent(_norm(n).trim(), () => i);
      }
    }
  }
  Ingredient? look(String n) {
    if (n.isEmpty) return null;
    for (final t in [n, '${n}s', '${n}es', if (n.endsWith('s')) n.substring(0, n.length - 1), if (n.endsWith('es')) n.substring(0, n.length - 2)]) {
      final hit = _known[t];
      if (hit != null) return hit;
    }
    final own = ingredients['own_${n.replaceAll(' ', '_')}'];
    return own;
  }

  final clean = _norm(name.replaceAll(RegExp(r'\(.*?\)'), ' ').split(',').first).trim();
  final bare = clean.split(' ').where((w) => !_describing.contains(w)).join(' ');
  return look(clean) ?? look(bare);
}

/// What a name nobody has taught Alfredo probably contains. Errs on the side
/// of saying so, because it is used to keep allergies out of a meal.
Set<Holds> guessContents(String name) {
  final n = _norm(name);
  bool any(String words) => RegExp('\\b($words)').hasMatch(n);
  // "Coconut milk" has no dairy and "peanut butter" no butter.
  final plant = any('coconut|oat milk|soy milk|soya|almond milk|rice milk|vegan|plant|peanut butter|cocoa butter|nut butter|almond butter');
  return {
    if (any('chicken|turkey|duck|poultry|goose|quail')) Holds.poultry,
    if (any('mince|ground (beef|pork|lamb|meat|turkey|chicken)|sausage|keema|meatball|burger patt')) Holds.mince,
    if (any('pork|bacon|ham\\b|prosciutto|pancetta|chorizo|salami|lard|guanciale|pepperoni')) Holds.pork,
    if (any('beef|steak|brisket|veal|oxtail|gelatin')) Holds.beef,
    if (any('lamb|mutton|goat meat|venison')) Holds.lamb,
    if (any('fish|salmon|tuna|cod\\b|haddock|anchov|sardine|mackerel|trout|bonito|dashi|worcester|halibut|sea bass|tilapia|roe|caviar')) Holds.fish,
    if (any('prawn|shrimp|crab|lobster|mussel|clam|oyster|squid|octopus|scallop|shellfish|langoustine|calamari')) Holds.shellfish,
    if (any('egg(?!plant)|mayo|meringue|aioli|brioche')) Holds.egg,
    if (!plant && any('milk|cream|butter(?!nut|bean| bean)|cheese|yog|curd|paneer|ghee|whey|mozzarella|parmesan|feta|ricotta|mascarpone|halloumi|gruyere|brie|custard|creme|kefir|labneh')) Holds.dairy,
    if (any('wheat|flour|bread|pasta|noodle|spaghetti|macaroni|couscous|bulgur|barley|rye|semolina|seitan|panko|cracker|biscuit|pastry|bun\\b|buns|pita|naan|bagel|baguette|soy sauce|malt|tortellini|gnocchi|filo|phyllo|beer|brioche|croissant') &&
        !any('rice (flour|noodle)|corn flour|cornflour|gluten free|almond flour|chickpea flour|gram flour|buckwheat|glass noodle')) Holds.gluten,
    if (any('almond|cashew|walnut|pecan|pistachio|hazelnut|macadamia|brazil nut|pine nut|praline|marzipan|nutella|mixed nuts|pesto')) Holds.nuts,
    if (any('peanut|groundnut|satay')) Holds.peanut,
    if (any('sesame|tahini|hummus|zaatar|za atar|furikake|halva')) Holds.sesame,
    if (any('soy|soya|tofu|miso|edamame|tempeh|tamari|teriyaki|hoisin|gochujang|doenjang')) Holds.soy,
    if (any('honey')) Holds.honey,
    if (any('wine|beer|sake|mirin|brandy|rum\\b|vodka|sherry|marsala|whisk(e)?y|liqueur')) Holds.alcohol,
  };
}

/// Makes an ingredient out of a name Alfredo has not seen before.
Ingredient inventIngredient(String name, {String unit = '', Set<Holds> contains = const {}}) {
  final clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
  final slug = clean.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\u0900-\u097f]+'), '_').replaceAll(RegExp(r'^_|_$'), '');
  final inside = {...contains, ...guessContents(clean)};
  final fresh = inside.any((c) => c.isMeat || c == Holds.fish || c == Holds.shellfish);
  return Ingredient(
    'own_$slug',
    clean.isEmpty ? 'Something' : '${clean[0].toUpperCase()}${clean.substring(1)}',
    unit,
    fresh ? Aisle.meat : inside.contains(Holds.dairy) || inside.contains(Holds.egg) ? Aisle.dairy : Aisle.jars,
    place: fresh || inside.contains(Holds.dairy) ? Place.fridge : Place.cupboard,
    shelfDays: fresh ? 2 : inside.contains(Holds.dairy) ? 7 : null,
    contains: inside,
    own: true,
  );
}
