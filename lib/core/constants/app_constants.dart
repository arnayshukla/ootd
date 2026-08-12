/// App-wide constants
class AppConstants {
  AppConstants._();

  // App Info
  static const String appName = 'OOTD';
  static const String appFullName = 'Outfit of the Day';
  static const String appVersion = '1.0.0';

  // Onboarding
  static const int minClothingItems = 5;
  static const bool enableNewWardrobeImport = true;

  // Wardrobe defaults
  static const int defaultLaundryThreshold = 5;
  static const int defaultOutfitRepeatCount = 3;

  // Image settings
  static const double maxImageWidth = 1024;
  static const double maxImageHeight = 1024;
  static const int imageQuality = 85;

  // Database
  static const String userProfileBox = 'user_profile';
  static const String clothingItemsBox = 'clothing_items';
  static const String outfitsBox = 'outfits';
  static const String outfitDraftBox = 'outfit_draft';
  static const String wardrobeImportDraftBox = 'wardrobe_import_draft';
  static const String stylePreferencesBox = 'style_preferences';
  static const String settingsBox = 'settings';

  // Animation durations
  static const Duration shortDuration = Duration(milliseconds: 200);
  static const Duration mediumDuration = Duration(milliseconds: 350);
  static const Duration longDuration = Duration(milliseconds: 500);
}

/// Clothing Categories
enum ClothingCategory {
  // Tops
  tshirt('T-Shirt', 'Casual short-sleeve tops'),
  shirt('Shirt', 'Button-up shirts, dress shirts'),
  blouse('Blouse', 'Women\'s dressy tops'),
  top('Top', 'Generic tops, crop tops'),
  tank('Tank Top', 'Sleeveless tops'),
  hoodie('Hoodie', 'Hooded sweatshirts'),
  sweatshirt('Sweatshirt', 'Crew neck sweatshirts without hood'),
  sweater('Sweater', 'Knit pullovers, cardigans'),

  // Bottoms
  jeans('Jeans', 'Denim pants'),
  pants('Pants', 'Casual pants, chinos'),
  trousers('Trousers', 'Formal pants, dress pants'),
  joggers('Joggers', 'Track pants, athletic pants'),
  shorts('Shorts', 'Short pants'),
  skirt('Skirt', 'Skirts of all lengths'),
  leggings('Leggings', 'Tight-fitting pants'),

  // Full body
  dress('Dress', 'Dresses, gowns'),
  jumpsuit('Jumpsuit', 'One-piece outfits'),

  // Outerwear
  jacket('Jacket', 'Casual jackets, denim jackets'),
  blazer('Blazer', 'Formal blazers, sport coats'),
  coat('Coat', 'Heavy coats, trench coats'),

  // Footwear
  sneakers('Sneakers', 'Athletic shoes, trainers'),
  boots('Boots', 'Ankle boots, knee boots'),
  shoes('Shoes', 'Casual shoes, loafers'),
  formalShoes('Formal Shoes', 'Dress shoes, oxfords'),
  heels('Heels', 'High heels, stilettos, pumps'),
  sandals('Sandals', 'Open-toe strappy footwear'),
  flipFlops('Flip Flops', 'Casual thong sandals'),

  // Accessories
  bag('Bag', 'Handbags, backpacks, purses'),
  hat('Hat', 'Hats, caps, beanies'),
  scarf('Scarf', 'Scarves, wraps'),
  belt('Belt', 'Belts'),
  watch('Watch', 'Wristwatches'),
  jewelry('Jewelry', 'Necklaces, bracelets, rings'),
  sunglasses('Sunglasses', 'Eyewear'),

  // Ethnic Wear (Indian)
  saree('Saree', 'Traditional draped garment'),
  lehenga('Lehenga', 'Skirt with choli and dupatta'),
  kurta('Kurta', 'Long tunic'),
  salwarKameez('Salwar Kameez', 'Tunic with loose pants'),
  sherwani('Sherwani', 'Men\'s ceremonial coat'),
  dhoti('Dhoti', 'Traditional wrapped garment'),
  dupatta('Dupatta', 'Long scarf');

  final String label;
  final String description;

  const ClothingCategory(this.label, this.description);

  // Helper to group categories for filtering
  bool get isTop => [
    tshirt,
    shirt,
    blouse,
    top,
    tank,
    hoodie,
    sweatshirt,
    sweater,
  ].contains(this);
  bool get isBottom =>
      [jeans, pants, trousers, joggers, shorts, skirt, leggings].contains(this);
  bool get isFullBody => [dress, jumpsuit].contains(this);
  bool get isOuterwear => [jacket, blazer, coat].contains(this);
  bool get isFootwear => [
    sneakers,
    boots,
    shoes,
    formalShoes,
    heels,
    sandals,
    flipFlops,
  ].contains(this);
  bool get isAccessory =>
      [bag, hat, scarf, belt, watch, jewelry, sunglasses].contains(this);
  bool get isEthnic => [
    saree,
    lehenga,
    kurta,
    salwarKameez,
    sherwani,
    dhoti,
    dupatta,
  ].contains(this);
}

/// Material Types
enum ClothingMaterial {
  cotton('Cotton'),
  polyester('Polyester'),
  wool('Wool'),
  linen('Linen'),
  silk('Silk'),
  denim('Denim'),
  leather('Leather'),
  synthetic('Synthetic'),
  blend('Blend'),
  other('Other');

  final String label;

  const ClothingMaterial(this.label);
}

/// Fit Types
enum FitType {
  slim('Slim'),
  regular('Regular'),
  relaxed('Relaxed'),
  oversized('Oversized'),
  fitted('Fitted'),
  loose('Loose'),
  other('Other');

  final String label;

  const FitType(this.label);
}

/// Style Types
enum StyleType {
  casual('Casual'),
  formal('Formal'),
  sporty('Sporty'),
  streetwear('Streetwear'),
  bohemian('Bohemian'),
  vintage('Vintage'),
  minimalist('Minimalist'),
  smart('Smart Casual'),
  lounge('Lounge/Home'),
  party('Party'),
  other('Other');

  final String label;

  const StyleType(this.label);
}

/// Occasion Types for outfit generation
enum OccasionType {
  casual('Casual Day'),
  work('Work/Office'),
  formal('Formal Event'),
  date('Date Night'),
  party('Party'),
  brunch('Brunch'),
  dinner('Dinner'),
  outdoor('Outdoor/Active'),
  travel('Travel'),
  festival('Festival'),
  home('Home/Lounge');

  final String label;

  const OccasionType(this.label);
}

/// Time of Day
enum TimeOfDayType {
  morning('Morning'),
  noon('Afternoon'),
  evening('Evening'),
  night('Night');

  final String label;

  const TimeOfDayType(this.label);
}

/// Accessory Types for detailed categorization
enum AccessoryType {
  watch('Watch'),
  sunglasses('Sunglasses'),
  bracelet('Bracelet'),
  necklace('Necklace'),
  ring('Ring'),
  earrings('Earrings'),
  hat('Hat/Cap'),
  belt('Belt'),
  bag('Bag/Purse'),
  scarf('Scarf'),
  tie('Tie'),
  wallet('Wallet'),
  other('Other');

  final String label;

  const AccessoryType(this.label);
}

/// Clothing Size (Letter-based)
enum ClothingSize {
  xxs('XXS'),
  xs('XS'),
  s('S'),
  m('M'),
  l('L'),
  xl('XL'),
  xxl('2XL'),
  xxxl('3XL');

  final String label;

  const ClothingSize(this.label);
}

/// Numeric Size for bottoms
enum NumericSize {
  size26('26'),
  size28('28'),
  size30('30'),
  size32('32'),
  size34('34'),
  size36('36'),
  size38('38'),
  size40('40');

  final String label;

  const NumericSize(this.label);
}

/// Footwear Size (US sizing)
enum FootwearSize {
  us6('US 6'),
  us6_5('US 6.5'),
  us7('US 7'),
  us7_5('US 7.5'),
  us8('US 8'),
  us8_5('US 8.5'),
  us9('US 9'),
  us9_5('US 9.5'),
  us10('US 10'),
  us10_5('US 10.5'),
  us11('US 11'),
  us11_5('US 11.5'),
  us12('US 12'),
  us13('US 13'),
  us14('US 14');

  final String label;

  const FootwearSize(this.label);
}

/// Footwear-specific style options
enum FootwearStyle {
  athletic('Athletic/Sneakers'),
  casual('Casual'),
  formal('Formal/Dress'),
  boots('Boots'),
  sandals('Sandals/Flip-flops'),
  loafers('Loafers'),
  heels('Heels');

  final String label;

  const FootwearStyle(this.label);
}

/// Pattern Types
enum Pattern {
  solid('Solid', 'No pattern'),
  striped('Striped', 'Horizontal or vertical stripes'),
  checked('Checked', 'Checkered or plaid'),
  floral('Floral', 'Flower patterns'),
  geometric('Geometric', 'Geometric shapes'),
  polkaDot('Polka Dot', 'Dotted pattern'),
  animalPrint('Animal Print', 'Leopard, zebra, etc.'),
  abstract('Abstract', 'Abstract designs'),
  other('Other', 'Custom pattern');

  final String label;
  final String description;

  const Pattern(this.label, this.description);
}

/// Season Tags
enum Season {
  spring('Spring', '🌸'),
  summer('Summer', '☀️'),
  fall('Fall', '🍂'),
  winter('Winter', '❄️'),
  allSeason('All Season', '🔄');

  final String label;
  final String emoji;

  const Season(this.label, this.emoji);
}
