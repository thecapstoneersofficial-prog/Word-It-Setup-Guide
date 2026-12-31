# Word'It: levels, pictures and credits

Everything `sql/2_levels.sql` puts in the game: 3 stages with 51 levels, 6 daily puzzles, every answer, and the source and licence of every picture. The pictures themselves are in `storage/game-images.zip` (README.md, Step 3).

> **The answers are in this file and in `sql/2_levels.sql`.** Anyone who can open this repository can read them. Before you launch your own game, change some levels or add new ones (README.md, "Customising").

## Stages

| Stage | ID | Levels | Game board cover | Stage Selection card |
|---|---|---|---|---|
| Nature | `nature` | 17 | `covers/nature.webp` | `cards/nature.webp` |
| Sports | `sports` | 17 | `covers/sports.webp` | `cards/sports.webp` |
| Food | `food` | 17 | `covers/food.webp` | `cards/food.webp` |
| Daily puzzle | `daily` | 6 | `covers/nature.webp` | none: a hidden stage that turns over one puzzle a day |

The app reads each stage's card picture from its own Stage Selection page, not from the database (README.md, Step 6).

## Levels

Each level shows two pictures; their names joined make the answer. The player builds it from the 10 letters shown, in any order. After solving, the Level Completed popup shows the fact in the last column.

### Nature (17 levels)

| Level | ID | Answer | Reads as | Letters | Pictures | Fact shown after solving |
|---|---|---|---|---|---|---|
| 1 | p001 | **SUNFLOWER** | SUN + FLOWER | R L U E O W N F S T | `nature/p001/a.webp`, `nature/p001/b.webp` | Young sunflowers turn to follow the sun across the sky. |
| 2 | p002 | **RAINDROP** | RAIN + DROP | I R R L E N D A O P | `nature/p002/a.webp`, `nature/p002/b.webp` | A falling raindrop is shaped more like a bun than a teardrop. |
| 3 | p003 | **SNOWFLAKE** | SNOW + FLAKE | I F L A K W E N S O | `nature/p003/a.webp`, `nature/p003/b.webp` | Most snowflakes have six sides because of the way ice crystals grow. |
| 4 | p004 | **MOONLIGHT** | MOON + LIGHT | O O B T G I N M L H | `nature/p004/a.webp`, `nature/p004/b.webp` | Moonlight is sunlight bouncing off the surface of the Moon. |
| 5 | p005 | **RAINBOW** | RAIN + BOW | O N I W B E D A R T | `nature/p005/a.webp`, `nature/p005/b.webp` | Sunlight bends through raindrops and spreads into a curved, coloured bow. |
| 6 | p016 | **STARFISH** | STAR + FISH | H E F A I S T L S R | `nature/p016/a.webp`, `nature/p016/b.webp` | Starfish are not fish at all. They are sea stars, cousins of sea urchins. |
| 7 | p017 | **WATERFALL** | WATER + FALL | F N E T A W R L L A | `nature/p017/a.webp`, `nature/p017/b.webp` | Angel Falls in Venezuela is the tallest waterfall in the world, at 979 metres. |
| 8 | p022 | **LADYBUG** | LADY + BUG | U Y G R A D B E S L | `nature/p022/a.webp`, `nature/p022/b.webp` | Ladybugs eat aphids, tiny insects that damage garden plants. |
| 9 | p023 | **SEAHORSE** | SEA + HORSE | E E A R T O S S H L | `nature/p023/a.webp`, `nature/p023/b.webp` | Seahorse fathers carry the eggs in a pouch until the babies hatch. |
| 10 | p024 | **BULLFROG** | BULL + FROG | R L O F A B L E U G | `nature/p024/a.webp`, `nature/p024/b.webp` | The bullfrog is named for its deep call, which sounds like a bellowing bull. |
| 11 | p025 | **HEDGEHOG** | HEDGE + HOG | R E H G O H G S D E | `nature/p025/a.webp`, `nature/p025/b.webp` | Hedgehogs got their name from searching hedges for food and grunting like pigs. |
| 12 | p026 | **FOXGLOVE** | FOX + GLOVE | X T O F E R L V O G | `nature/p026/a.webp`, `nature/p026/b.webp` | Foxglove flowers grow in tall spikes of bells. The plant is poisonous to eat. |
| 13 | p027 | **BUTTERFLY** | BUTTER + FLY | Y T U F L S E B T R | `nature/p027/a.webp`, `nature/p027/b.webp` | Butterflies taste with their feet. |
| 14 | p028 | **TREEHOUSE** | TREE + HOUSE | O U S L E T E H E R | `nature/p028/a.webp`, `nature/p028/b.webp` | A treehouse rests on the tree itself, so builders choose strong, healthy trees. |
| 15 | p029 | **EARTHWORM** | EARTH + WORM | E W O H R T S R M A | `nature/p029/a.webp`, `nature/p029/b.webp` | Earthworms have no lungs. They breathe through their skin. |
| 16 | p030 | **TOADSTOOL** | TOAD + STOOL | O S O L T D O A T R | `nature/p030/a.webp`, `nature/p030/b.webp` | Toadstool is an old name for a mushroom, often one that is poisonous. |
| 17 | p031 | **SANDCASTLE** | SAND + CASTLE | S T E C L S D A A N | `nature/p031/a.webp`, `nature/p031/b.webp` | Damp sand builds a stronger castle than dry sand, because water helps the grains stick. |

### Sports (17 levels)

| Level | ID | Answer | Reads as | Letters | Pictures | Fact shown after solving |
|---|---|---|---|---|---|---|
| 1 | p011 | **BASKETBALL** | BASKET + BALL | E A L T L A S B K B | `sports/p011/a.webp`, `sports/p011/b.webp` | The first basketball games used a peach basket as the hoop. |
| 2 | p012 | **FOOTBALL** | FOOT + BALL | N O L E L O A T F B | `sports/p012/a.webp`, `sports/p012/b.webp` | Football players move the ball mostly with their feet. |
| 3 | p013 | **HANDBALL** | HAND + BALL | H D A L B E A O L N | `sports/p013/a.webp`, `sports/p013/b.webp` | In handball, players pass and throw the ball with their hands. |
| 4 | p014 | **SKATEBOARD** | SKATE + BOARD | K B E A D T S A O R | `sports/p014/a.webp`, `sports/p014/b.webp` | The first skateboards were roller-skate wheels fixed to wooden boards. |
| 5 | p015 | **SNOWBOARD** | SNOW + BOARD | N S T B O R W A D O | `sports/p015/a.webp`, `sports/p015/b.webp` | An early snowboard, the Snurfer, was made by joining two skis together. |
| 6 | p020 | **SKYDIVE** | SKY + DIVE | D V T K L I O S E Y | `sports/p020/a.webp`, `sports/p020/b.webp` | Skydivers fall at about 200 km/h before they open their parachutes. |
| 7 | p021 | **SWIMSUIT** | SWIM + SUIT | A E M I I W S S T U | `sports/p021/a.webp`, `sports/p021/b.webp` | Early swimsuits were made of wool, which grew heavy in the water. |
| 8 | p042 | **KNEEPAD** | KNEE + PAD | T N K P E A S D E L | `sports/p042/a.webp`, `sports/p042/b.webp` | Kneepads protect your knees when you skate, play volleyball or slide. |
| 9 | p043 | **RACECAR** | RACE + CAR | N R E R C T A S A C | `sports/p043/a.webp`, `sports/p043/b.webp` | RACECAR reads the same forwards and backwards. |
| 10 | p044 | **GOALPOST** | GOAL + POST | S O N L E P G O T A | `sports/p044/a.webp`, `sports/p044/b.webp` | The posts of a football goal stand 7.32 metres apart. |
| 11 | p045 | **HEADBAND** | HEAD + BAND | N H A R B A D D E S | `sports/p045/a.webp`, `sports/p045/b.webp` | A sports headband soaks up sweat so it does not run into your eyes. |
| 12 | p046 | **SAILBOAT** | SAIL + BOAT | B O N T R S L I A A | `sports/p046/a.webp`, `sports/p046/b.webp` | A sailboat can travel into the wind by zigzagging, which sailors call tacking. |
| 13 | p047 | **SHOELACE** | SHOE + LACE | T C E E A L R O S H | `sports/p047/a.webp`, `sports/p047/b.webp` | The small plastic tip at the end of a shoelace is called an aglet. |
| 14 | p048 | **WINDSURF** | WIND + SURF | S I R E F D N A U W | `sports/p048/a.webp`, `sports/p048/b.webp` | Windsurfers steer by tilting the sail forward and back. |
| 15 | p049 | **STOPWATCH** | STOP + WATCH | A S E C T T H O P W | `sports/p049/a.webp`, `sports/p049/b.webp` | Sprint races are timed to a hundredth of a second. |
| 16 | p050 | **KETTLEBELL** | KETTLE + BELL | E K E L L T T B E L | `sports/p050/a.webp`, `sports/p050/b.webp` | A kettlebell is an iron ball with a handle, shaped a bit like a kettle. |
| 17 | p051 | **MOUTHGUARD** | MOUTH + GUARD | G A U M U R T D O H | `sports/p051/a.webp`, `sports/p051/b.webp` | A mouthguard protects your teeth in sports like boxing, hockey and rugby. |

### Food (17 levels)

| Level | ID | Answer | Reads as | Letters | Pictures | Fact shown after solving |
|---|---|---|---|---|---|---|
| 1 | p006 | **PANCAKE** | PAN + CAKE | E R C T P K A A S N | `food/p006/a.webp`, `food/p006/b.webp` | A pancake is a thin, flat cake cooked in a frying pan. |
| 2 | p007 | **CUPCAKE** | CUP + CAKE | C A C L O T K E P U | `food/p007/a.webp`, `food/p007/b.webp` | Early cupcakes were baked in cups, and their ingredients were measured by the cup. |
| 3 | p008 | **EGGPLANT** | EGG + PLANT | L R E G N P A G T O | `food/p008/a.webp`, `food/p008/b.webp` | Early eggplants were small, white and shaped like eggs. |
| 4 | p009 | **MEATBALL** | MEAT + BALL | M E R A I A L L T B | `food/p009/a.webp`, `food/p009/b.webp` | A meatball is minced meat rolled into a ball and cooked. |
| 5 | p010 | **CHEESECAKE** | CHEESE + CAKE | E E A E H E S C K C | `food/p010/a.webp`, `food/p010/b.webp` | Cheesecake gets its creamy filling from soft cheese such as cream cheese. |
| 6 | p018 | **PINEAPPLE** | PINE + APPLE | T P L E P N I P E A | `food/p018/a.webp`, `food/p018/b.webp` | European explorers named the fruit pineapple because it looked like a pine cone. |
| 7 | p019 | **STRAWBERRY** | STRAW + BERRY | S A R R E Y B R T W | `food/p019/a.webp`, `food/p019/b.webp` | A strawberry carries its seeds on the outside, about 200 on each berry. |
| 8 | p032 | **PEANUT** | PEA + NUT | O R C E A T U S P N | `food/p032/a.webp`, `food/p032/b.webp` | Peanuts are not true nuts. They are legumes, like peas and beans. |
| 9 | p033 | **TEAPOT** | TEA + POT | P L A R S T E C O T | `food/p033/a.webp`, `food/p033/b.webp` | Teapots were first made in China hundreds of years ago. |
| 10 | p034 | **OATMEAL** | OAT + MEAL | R T E S A A O M N L | `food/p034/a.webp`, `food/p034/b.webp` | Oatmeal is oats cooked in water or milk until soft. |
| 11 | p035 | **HAMBURGER** | HAM + BURGER | M E U S B H R G R A | `food/p035/a.webp`, `food/p035/b.webp` | The hamburger is named after the city of Hamburg in Germany, not after ham. |
| 12 | p036 | **MILKSHAKE** | MILK + SHAKE | K R S K I H M L A E | `food/p036/a.webp`, `food/p036/b.webp` | A milkshake is milk and ice cream shaken or blended until frothy. |
| 13 | p037 | **HONEYCOMB** | HONEY + COMB | N O E B Y C H S M O | `food/p037/a.webp`, `food/p037/b.webp` | Bees build honeycomb from wax, in six-sided cells that store honey. |
| 14 | p038 | **CANDYCANE** | CANDY + CANE | D A C C S N A N E Y | `food/p038/a.webp`, `food/p038/b.webp` | A candy cane is a striped candy stick with a hook, like a walking cane. |
| 15 | p039 | **WATERMELON** | WATER + MELON | E O R A L T E M N W | `food/p039/a.webp`, `food/p039/b.webp` | A watermelon is about 92 percent water. |
| 16 | p040 | **GRAPEFRUIT** | GRAPE + FRUIT | G R T R F U E I A P | `food/p040/a.webp`, `food/p040/b.webp` | Grapefruits grow in bunches on the tree, a bit like grapes. |
| 17 | p041 | **BREADSTICK** | BREAD + STICK | R T C S I K B D A E | `food/p041/a.webp`, `food/p041/b.webp` | Breadsticks, called grissini in Italy, first came from the city of Turin. |

### Daily puzzles (6)

One of these is the daily puzzle each day, in turn. They reuse pictures from the stage levels.

| No. | ID | Answer | Reads as | Letters | Pictures | Fact shown after solving |
|---|---|---|---|---|---|---|
| 1 | p101 | **CUPBOARD** | CUP + BOARD | C O R B E U A D P S | `food/p007/a.webp`, `sports/p014/b.webp` | A cupboard was first a board, or shelf, where cups and plates were set out. |
| 2 | p102 | **SNOWBALL** | SNOW + BALL | B N S W E L O T L A | `nature/p003/a.webp`, `sports/p013/b.webp` | Snow packs into a ball best when it is slightly wet and just below freezing. |
| 3 | p103 | **SUNLIGHT** | SUN + LIGHT | N U H L R T G I E S | `nature/p001/a.webp`, `nature/p004/b.webp` | Sunlight takes about eight minutes to travel from the Sun to Earth. |
| 4 | p104 | **MOONCAKE** | MOON + CAKE | S N M R K C O A O E | `nature/p004/a.webp`, `food/p010/b.webp` | Mooncakes are shared at the Mid-Autumn Festival, when the full moon is at its brightest. |
| 5 | p105 | **EGGCUP** | EGG + CUP | R A O E T U G G C P | `food/p008/a.webp`, `food/p007/a.webp` | An eggcup holds a boiled egg upright so it can be eaten with a spoon. |
| 6 | p106 | **SNOWDROP** | SNOW + DROP | R O P E S N D O L W | `sports/p015/a.webp`, `nature/p002/b.webp` | Snowdrops are among the first flowers of the year, often pushing up through the snow. |

## Picture credits

The 102 clue pictures, cropped to 640 × 640 px and saved as WebP. Licences: Pexels License (99), CC0 (3). The game's About page lists the photographers too.

| Picture | Shows | Photographer | Licence | Source |
|---|---|---|---|---|
| `food/p006/a.webp` | An empty black frying pan on a wooden table | Engin Akyurt | Pexels License | https://www.pexels.com/photo/cast-iron-skillet-on-table-with-species-1435909/ |
| `food/p006/b.webp` | A slice of chocolate layer cake on a plate | Cesar Eduardo | Pexels License | https://www.pexels.com/photo/30699756/ |
| `food/p007/a.webp` | A plain white cup on a saucer | Artem Podrez | Pexels License | https://www.pexels.com/photo/6800935/ |
| `food/p007/b.webp` | A slice of striped layer cake with berry filling | Natalia Sevruk | Pexels License | https://www.pexels.com/photo/28042335/ |
| `food/p008/a.webp` | A single brown egg on a dark surface | Ben Molyneux | Pexels License | https://www.pexels.com/photo/19891634/ |
| `food/p008/b.webp` | A green leafy plant in a white pot | Zoe Tao | Pexels License | https://www.pexels.com/photo/12207825/ |
| `food/p009/a.webp` | A raw cut of red meat on a wooden board | Kristya Nugraha | Pexels License | https://www.pexels.com/photo/close-up-of-raw-steak-meat-5045090/ |
| `food/p009/b.webp` | A yellow ball on a black background | icon0 com | Pexels License | https://www.pexels.com/photo/floating-tennis-ball-226584/ |
| `food/p010/a.webp` | Wedges of yellow hard cheese | Ilo Frey | Pexels License | https://www.pexels.com/photo/close-up-of-rustic-cheese-wheels-and-wedges-38770265/ |
| `food/p010/b.webp` | A round two-layer cake with white frosting | Yulia Oliinychenko | Pexels License | https://www.pexels.com/photo/studio-shot-of-a-creamy-cake-19651099/ |
| `food/p018/a.webp` | A pine branch with green needles and small cones | Brett Sayles | Pexels License | https://www.pexels.com/photo/close-up-photo-of-pine-tree-1073072/ |
| `food/p018/b.webp` | A single red apple on a white surface | Evgeniy Alekseyev | Pexels License | https://www.pexels.com/photo/one-red-apple-7333127/ |
| `food/p019/a.webp` | A glass full of pink drinking straws on a blue background | Arturo A | Pexels License | https://www.pexels.com/photo/close-up-of-a-glass-with-pink-plastic-straws-15049105/ |
| `food/p019/b.webp` | A pile of fresh blueberries | K | Pexels License | https://www.pexels.com/photo/close-up-photo-of-blueberries-2539170/ |
| `food/p032/a.webp` | A bowl of green peas with an open pea pod | R Khalil | Pexels License | https://www.pexels.com/photo/green-peas-on-white-ceramic-bowl-768089/ |
| `food/p032/b.webp` | Close-up of walnuts in their shells | Mustafa Akın | Pexels License | https://www.pexels.com/photo/close-up-of-unshelled-walnuts-for-health-and-nutrition-39432877/ |
| `food/p033/a.webp` | A cup of tea with a slice of lemon | betül nur akyürek | Pexels License | https://www.pexels.com/photo/tea-cup-with-lemon-slice-by-lakeside-34835064/ |
| `food/p033/b.webp` | Large steel cooking pots on a stove | Mateusz Feliksik | Pexels License | https://www.pexels.com/photo/stainless-steel-pots-on-a-stove-13533551/ |
| `food/p034/a.webp` | Golden oat seed heads against a green background | Irshad Ahmad | Pexels License | https://www.pexels.com/photo/close-up-of-oat-plant-with-green-background-33742338/ |
| `food/p034/b.webp` | A plated dinner of meat, carrots and asparagus | Rene Terp | Pexels License | https://www.pexels.com/photo/cooked-meat-with-vegetable-garnish-on-white-plate-1327393/ |
| `food/p035/a.webp` | Slices of ham on a serving board | TUBARONES PHOTOGRAPHY | Pexels License | https://www.pexels.com/photo/ham-slices-with-chive-9670688/ |
| `food/p035/b.webp` | A tall burger with cheese and bacon on a wooden board | Natan Machado Fotografia Gastronômica | Pexels License | https://www.pexels.com/photo/delicious-burgers-on-wooden-boards-on-table-15010285/ |
| `food/p036/a.webp` | A glass of milk on a stone ledge | Pixabay | CC0 | https://www.pexels.com/photo/clear-milk-glass-236010/ |
| `food/p036/b.webp` | Two people shaking hands | Bia Limova | Pexels License | https://www.pexels.com/photo/professional-handshake-in-business-meeting-33175650/ |
| `food/p037/a.webp` | Small jars of honey with wooden dippers | Rachel Claire | Pexels License | https://www.pexels.com/photo/honey-in-glass-jars-5865194/ |
| `food/p037/b.webp` | A woman combing her long hair with a wooden comb | cottonbro studio | Pexels License | https://www.pexels.com/photo/woman-in-white-crew-neck-shirt-combing-her-hair-6144285/ |
| `food/p038/a.webp` | A pile of colourful wrapped sweets | Ilo Frey | Pexels License | https://www.pexels.com/photo/selective-focus-photography-of-candies-2350388/ |
| `food/p038/b.webp` | Colourful walking canes laid out side by side | Dai Walk | Pexels License | https://www.pexels.com/photo/colorful-designer-walking-canes-display-38029990/ |
| `food/p039/a.webp` | A tall glass of water by a turquoise sea | Ela F. Yegen Koumpos | Pexels License | https://www.pexels.com/photo/glass-of-water-by-the-turquoise-sea-34199673/ |
| `food/p039/b.webp` | Half an orange melon on a linen cloth | Cup of Couple | Pexels License | https://www.pexels.com/photo/a-sliced-melon-on-a-piece-of-cloth-7657263/ |
| `food/p040/a.webp` | A bunch of ripe purple grapes on the vine | Tahir Xəlfəquliyev | Pexels License | https://www.pexels.com/photo/close-up-of-ripe-purple-grapes-in-vineyard-33344322/ |
| `food/p040/b.webp` | Baskets of oranges and other fruit at a market | M Kamran Arvi | Pexels License | https://www.pexels.com/photo/fruit-in-baskets-16243826/ |
| `food/p041/a.webp` | Two golden loaves of bread | Pixabay | CC0 | https://www.pexels.com/photo/two-brown-baked-breads-on-table-209206/ |
| `food/p041/b.webp` | A bundle of thin wooden sticks tied together | Umar Aliyu | Pexels License | https://www.pexels.com/photo/bundle-of-wooden-sticks-in-outdoor-market-34599424/ |
| `nature/p001/a.webp` | A bright sun disk glowing in an orange sky | Sam Clickx | Pexels License | https://www.pexels.com/photo/the-sun-across-the-orange-sky-14472872/ |
| `nature/p001/b.webp` | A single pink flower on a pink background | Mike Murray | Pexels License | https://www.pexels.com/photo/pink-flower-on-pink-background-5907666/ |
| `nature/p002/a.webp` | Heavy rain streaks falling under a street light at night | Xuân Thống Trần | Pexels License | https://www.pexels.com/photo/19129175/ |
| `nature/p002/b.webp` | A single water drop splashing into still water | Quang Nguyen Vinh | Pexels License | https://www.pexels.com/photo/10615852/ |
| `nature/p003/a.webp` | Fresh white snow covering tree branches | cottonbro studio | Pexels License | https://www.pexels.com/photo/7353576/ |
| `nature/p003/b.webp` | Golden breakfast cereal flakes falling against a dark background | Lucas | Pexels License | https://www.pexels.com/photo/a-few-cornflakes-fall-in-bowl-13463686/ |
| `nature/p004/a.webp` | A full moon on a black night sky | Ludwig Kwan | Pexels License | https://www.pexels.com/photo/6974208/ |
| `nature/p004/b.webp` | A glowing light bulb in the dark | Daniel Reche | Pexels License | https://www.pexels.com/photo/1556704/ |
| `nature/p005/a.webp` | Rain splashing onto a wet surface | Pixabay | Pexels License | https://www.pexels.com/photo/rain-drops-459451/ |
| `nature/p005/b.webp` | A large red ribbon bow | Laura James | Pexels License | https://www.pexels.com/photo/gift-box-decorated-with-red-ribbon-6102143/ |
| `nature/p016/a.webp` | A glittering gold star decoration hanging on a string | Burak The Weekender | Pexels License | https://www.pexels.com/photo/close-up-photography-of-star-covered-with-glitters-735871/ |
| `nature/p016/b.webp` | An orange fish swimming against a black background | Daniel Franco | Pexels License | https://www.pexels.com/photo/goldfish-on-black-background-15443896/ |
| `nature/p017/a.webp` | Rippling blue water lit by sunlight | Pixabay | Pexels License | https://www.pexels.com/photo/blue-body-of-water-261152/ |
| `nature/p017/b.webp` | Orange autumn maple leaves against a blue sky | AS Photography | Pexels License | https://www.pexels.com/photo/orange-maple-tree-during-daytime-94848/ |
| `nature/p022/a.webp` | A smiling woman in a white top with her arms crossed | Alexander Mass | Pexels License | https://www.pexels.com/photo/elegant-portrait-of-a-confident-woman-39325101/ |
| `nature/p022/b.webp` | A striped beetle on a green leaf | cassius cardoso | Pexels License | https://www.pexels.com/photo/close-up-of-a-beetle-sitting-on-a-leaf-26545021/ |
| `nature/p023/a.webp` | Deep blue sea meeting a clear sky at the horizon | Je Hwan Lee | Pexels License | https://www.pexels.com/photo/endless-blue-ocean-horizon-under-clear-sky-36475851/ |
| `nature/p023/b.webp` | A brown horse with a white blaze looking out of a stable window | Ali Senan Köroğlu | Pexels License | https://www.pexels.com/photo/close-up-portrait-of-a-brown-horse-in-a-barn-32286998/ |
| `nature/p024/a.webp` | A pale bull standing in a green pasture | Antonio López | Pexels License | https://www.pexels.com/photo/majestic-bull-in-natural-pastoral-landscape-35844489/ |
| `nature/p024/b.webp` | A bright green frog sitting on a rock | Fotis Michalainas | Pexels License | https://www.pexels.com/photo/vibrant-green-frog-resting-on-rocky-terrain-30835534/ |
| `nature/p025/a.webp` | A neatly trimmed green hedge beside a path | Haberdoedas Photography | Pexels License | https://www.pexels.com/photo/tranquil-alley-with-lush-green-hedges-32460001/ |
| `nature/p025/b.webp` | A young pig standing on a gravel farmyard | Keith Cassill | Pexels License | https://www.pexels.com/photo/piglet-on-a-farm-in-ohio-usa-37073014/ |
| `nature/p026/a.webp` | A red fox looking straight at the camera | Tomáš Malík | Pexels License | https://www.pexels.com/photo/a-fox-sitting-outdoors-23914490/ |
| `nature/p026/b.webp` | Two hands in white protective gloves | Sora Shimazaki | Pexels License | https://www.pexels.com/photo/anonymous-woman-hands-in-protective-gloves-in-blue-studio-5938655/ |
| `nature/p027/a.webp` | A soft block of yellow butter in a dish | Lupa Byds | Pexels License | https://www.pexels.com/photo/stick-of-butter-on-a-cutting-board-12162627/ |
| `nature/p027/b.webp` | A housefly resting on a green leaf | Eco Graphy | Pexels License | https://www.pexels.com/photo/fly-on-leaf-19057181/ |
| `nature/p028/a.webp` | A single tree on a green hill under a cloudy sky | Volker Thimm | Pexels License | https://www.pexels.com/photo/a-tree-in-the-middle-of-a-field-10018238/ |
| `nature/p028/b.webp` | A two-storey house with a white garage door | Curtis Adams | Pexels License | https://www.pexels.com/photo/white-and-gray-house-under-the-blue-sky-4832530/ |
| `nature/p029/a.webp` | Planet Earth seen from space | Zelch Csaba | Pexels License | https://www.pexels.com/photo/earth-from-space-showing-continents-and-oceans-30596254/ |
| `nature/p029/b.webp` | A pink worm crawling across damp soil | Leni | Pexels License | https://www.pexels.com/photo/earthworm-on-brown-soil-7670144/ |
| `nature/p030/a.webp` | A brown warty toad on rocky ground | Helmut Retsch | Pexels License | https://www.pexels.com/photo/close-up-of-a-common-toad-on-rocky-ground-37017323/ |
| `nature/p030/b.webp` | Two tall wooden stools in a kitchen | Max Vakhtbovych | Pexels License | https://www.pexels.com/photo/wooden-stools-placed-near-cabinets-in-kitchen-7046171/ |
| `nature/p031/a.webp` | Wind ripples across a sand dune | MART PRODUCTION | Pexels License | https://www.pexels.com/photo/photo-of-sand-dunes-in-a-desert-8869381/ |
| `nature/p031/b.webp` | A tall stone castle with many towers above a forest | Travel with Lenses | Pexels License | https://www.pexels.com/photo/majestic-eltz-castle-surrounded-by-lush-forests-38279152/ |
| `sports/p011/a.webp` | An empty woven wicker basket with a handle | Tofros.com | Pexels License | https://www.pexels.com/photo/white-wicker-basket-on-brick-surface-274050/ |
| `sports/p011/b.webp` | A striped ball floating in a blue pool | Andres Victorero | Pexels License | https://www.pexels.com/photo/beach-ball-floating-on-water-7449674/ |
| `sports/p012/a.webp` | A bare foot standing on tiptoe | ROCKETMANN TEAM | Pexels License | https://www.pexels.com/photo/9486779/ |
| `sports/p012/b.webp` | A yellow ball resting on green grass | Simon Gough | Pexels License | https://www.pexels.com/photo/soccer-ball-on-grass-15589132/ |
| `sports/p013/a.webp` | An open hand with the palm facing forward | Kevin Malik | Pexels License | https://www.pexels.com/photo/person-s-hand-doing-stop-hand-sign-9017588/ |
| `sports/p013/b.webp` | A pastel striped ball on a pale pink floor | Rodion Kutsaiev | Pexels License | https://www.pexels.com/photo/white-yellow-and-blue-ball-8566875/ |
| `sports/p014/a.webp` | A white roller skate with pink wheels | Laura Stanley | Pexels License | https://www.pexels.com/photo/2005992/ |
| `sports/p014/b.webp` | A flat rectangular wooden board | Engin Akyurt | Pexels License | https://www.pexels.com/photo/a-chopping-board-on-a-wooden-surface-7415265/ |
| `sports/p015/a.webp` | Deep snow covering the ground beside a wooden fence | Vlad Chețan | Pexels License | https://www.pexels.com/photo/3509418/ |
| `sports/p015/b.webp` | Long wooden boards standing side by side | Vladimir Gladkov | Pexels License | https://www.pexels.com/photo/6208155/ |
| `sports/p020/a.webp` | A blue sky with fluffy white clouds | icon0 com | Pexels License | https://www.pexels.com/photo/blue-sky-and-white-clouds-231009/ |
| `sports/p020/b.webp` | A man diving head first into a swimming pool | Kindel Media | Pexels License | https://www.pexels.com/photo/a-man-diving-in-the-pool-8688192/ |
| `sports/p021/a.webp` | A swimmer doing front crawl in a pool lane | David Hou | Pexels License | https://www.pexels.com/photo/competitive-swimmer-in-action-in-a-pool-30191394/ |
| `sports/p021/b.webp` | A dark suit, shirt and tie on a wooden hanger | Alexander Mass | Pexels License | https://www.pexels.com/photo/a-suit-and-tie-hanging-on-a-hanger-27871997/ |
| `sports/p042/a.webp` | A woman in sportswear holding her knee | Kindel Media | Pexels License | https://www.pexels.com/photo/close-up-of-woman-sitting-while-holding-knees-7298645/ |
| `sports/p042/b.webp` | A brown notepad with a pen | Cup of Couple | Pexels License | https://www.pexels.com/photo/close-up-shot-of-a-pen-on-a-notepad-7657381/ |
| `sports/p043/a.webp` | Women sprinting in a track race | William Warby | Pexels License | https://www.pexels.com/photo/women-running-on-track-19613736/ |
| `sports/p043/b.webp` | A red vintage car parked on a street | ENIO ENGENHEIRO | Pexels License | https://www.pexels.com/photo/vintage-cars-in-sunset-light-on-urban-street-36709317/ |
| `sports/p044/a.webp` | A football goal with a net on a grass field | Andrew Patrick Photo | Pexels License | https://www.pexels.com/photo/soccer-field-surrounded-by-trees-18026260/ |
| `sports/p044/b.webp` | A row of old wooden posts in the countryside | Candid Flaneur | Pexels License | https://www.pexels.com/photo/rustic-wooden-fence-in-english-countryside-32549256/ |
| `sports/p045/a.webp` | Side view of a young man's head | Bryce Carithers | Pexels License | https://www.pexels.com/photo/man-in-black-crew-neck-shirt-8929305/ |
| `sports/p045/b.webp` | A rock band playing guitars on stage | Pixabay | CC0 | https://www.pexels.com/photo/group-of-four-men-rock-band-210887/ |
| `sports/p046/a.webp` | Big white sails against a sunset sky | Airam Dato-on | Pexels License | https://www.pexels.com/photo/white-sails-of-sailboat-at-sunset-15186521/ |
| `sports/p046/b.webp` | A small rowing boat tied at a dock | Amoria Made | Pexels License | https://www.pexels.com/photo/serene-rowboat-by-tranquil-dockside-waters-29547116/ |
| `sports/p047/a.webp` | A pair of grey sneakers on a shiny display | Luis Quintero | Pexels License | https://www.pexels.com/photo/shoes-on-display-13536939/ |
| `sports/p047/b.webp` | Close-up of white lace fabric with a flower pattern | Maria Tyutina | Pexels License | https://www.pexels.com/photo/close-up-of-lace-fabric-7498815/ |
| `sports/p048/a.webp` | A white wind turbine under a blue sky | Scott Platt | Pexels License | https://www.pexels.com/photo/white-wind-turbines-under-the-blue-sky-10174791/ |
| `sports/p048/b.webp` | A surfer riding a turquoise wave, seen from above | Jess Loiterton | Pexels License | https://www.pexels.com/photo/man-creating-waves-wile-surfi-5232570/ |
| `sports/p049/a.webp` | A red stop sign against a blue sky | Efrem Efre | Pexels License | https://www.pexels.com/photo/sign-26148069/ |
| `sports/p049/b.webp` | A black wristwatch with a white face | Brunxs | Pexels License | https://www.pexels.com/photo/minimalist-black-and-white-analog-wristwatch-33524465/ |
| `sports/p050/a.webp` | A copper kettle and a steel kettle on a kitchen counter | H. Hümâ Yardim | Pexels License | https://www.pexels.com/photo/stainless-kettles-on-the-gas-stove-12974474/ |
| `sports/p050/b.webp` | A shiny golden bell hanging against the sky | Esmerald Heqimaj | Pexels License | https://www.pexels.com/photo/golden-bell-hanging-against-blue-sky-34445331/ |
| `sports/p051/a.webp` | A smiling mouth with pink lipstick | Shiny Diamond | Pexels License | https://www.pexels.com/photo/close-up-photo-of-woman-with-pink-lipstick-smiling-3762402/ |
| `sports/p051/b.webp` | A ceremonial guard in a red uniform and tall black hat | Sergio Benitez | Pexels License | https://www.pexels.com/photo/canadian-ceremonial-guard-in-traditional-uniform-35107257/ |

## Stage photos

Each stage uses one photo twice: as the cover behind the game board (`covers/`) and as its card on the Stage Selection page (`cards/`).

| Stage | Pictures | Photographer | Licence | Source |
|---|---|---|---|---|
| Nature | `covers/nature.webp`, `cards/nature.webp` | Matthew Montrone | Pexels License | https://www.pexels.com/photo/green-pine-trees-1179229/ |
| Sports | `covers/sports.webp`, `cards/sports.webp` | Lukas Hartmann | Pexels License | https://www.pexels.com/photo/running-field-photography-1127120/ |
| Food | `covers/food.webp`, `cards/food.webp` | Nguyen Ngoc Tien | Pexels License | https://www.pexels.com/photo/colorful-gourmet-buffet-spread-with-appetizers-32611697/ |

The daily puzzle uses the Nature cover.

## Everything else in the app

These come with the FlutterFlow project itself, not with this repository.

| What | Where in the app | Source | Licence |
|---|---|---|---|
| Outfit font | Every screen | Google Fonts | SIL Open Font License 1.1 |
| "Happy Vibes" background music | Settings > Music | Ruskerdax, https://opengameart.org/node/160228 | CC0 (public domain) |
| 16 sound effects | Tile taps, wrong guesses, hints, shuffles, coins, wins, the logo intro | Made for Word'It | Part of the template |
| 6 Lottie animations | The logo intro (light and dark), loading, success, sparkles, confetti | Made for Word'It | Part of the template |
| Logo, coins, backgrounds and the MyFlutterApp icon font | Every screen | The Word'It UI kit by The Capstoneers | Part of the template |
| 29 game illustrations and 12 player avatars | The reward, event and social screens | Drawn for Word'It | Part of the template |
| Race flag, podium medal and star trophy | Events, Ranks | The Word'It design files by The Capstoneers | Part of the template |

## The licences in brief

A summary only: read the licence pages before you publish, and replace any picture you are unsure about.

- **Pexels License** (https://www.pexels.com/license/): free to use, also in apps you sell; no credit required; you may edit the photos. Don't sell unaltered copies, don't offer the photos on other stock photo or wallpaper sites, don't show identifiable people in a bad light or as endorsing your product, and don't use a photo in your logo or trademark.
- **CC0** (https://creativecommons.org/publicdomain/zero/1.0/): public domain, no conditions.
- **SIL Open Font License 1.1** (https://openfontlicense.org): the font may be used and bundled in apps, including ones you sell; the font file itself may not be sold on its own.

Credit isn't required by any of these, but the game's About page credits the photographers anyway. If you add your own pictures, add their credits to `public.puzzle_clues` too (README.md, "Customising").
