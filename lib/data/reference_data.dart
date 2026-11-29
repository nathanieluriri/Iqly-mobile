/// Option lists mirrored verbatim from src/data/reference.ts in the web repo
/// (copied there from the shipped app). Values are what the API stores.
library;

import 'reference_data.g.dart';

class RefOption {
  const RefOption(this.value, this.label);

  final String value;
  final String label;
}

abstract final class Reference {
  static List<String> get states =>
      GeneratedReference.nigerianCities.keys.toList();

  static List<String> get universities => GeneratedReference.institutions
      .map((institution) => institution['name']!)
      .toList();

  static const genders = [
    RefOption('male', 'Male'),
    RefOption('female', 'Female'),
    RefOption('prefer_not_to_say', 'Prefer not to say'),
  ];

  static const occupations = [
    RefOption('student', 'Student'),
    RefOption('entrepreneur', 'Entrepreneur'),
    RefOption('employed', 'Employed'),
    RefOption('self_employed', 'Self-employed'),
    RefOption('unemployed', 'Unemployed'),
    RefOption('other', 'Other'),
  ];

  static const heardAbout = [
    RefOption('friend', 'Friend'),
    RefOption('social_media', 'Social media'),
    RefOption('youtube', 'YouTube'),
    RefOption('university_group', 'University group'),
    RefOption('whatsapp', 'WhatsApp'),
    RefOption('other', 'Other'),
  ];

  static const companyLevels = [
    RefOption('entry', 'Entry level'),
    RefOption('mid', 'Mid level'),
    RefOption('management', 'Management'),
    RefOption('senior', 'Senior level'),
    RefOption('executive', 'Executive level'),
  ];

  static const monthlyIncomeBands = [
    RefOption('under_50k', 'Under ₦50,000'),
    RefOption('50_100k', '₦50,000 to ₦100,000'),
    RefOption('100_200k', '₦100,001 to ₦200,000'),
    RefOption('200_500k', '₦200,001 to ₦500,000'),
    RefOption('over_500k', 'Over ₦500,000'),
    RefOption('prefer_not_to_say', 'Prefer not to say'),
  ];

  /// Only students name a university, and secondary school leavers have
  /// none to name.
  static bool namesUniversity(Object? occupation, String? education) =>
      occupation == 'student' ||
      (occupation is List && occupation.contains('student'));

  static const education = [
    RefOption('no_formal', 'No formal education'),
    RefOption('primary', 'Primary education'),
    RefOption('jss_bsce', 'JSS / BSCE'),
    RefOption('ssce', 'SSCE / WAEC'),
    RefOption('nd_nce', 'ND / NCE'),
    RefOption('hnd_bsc', 'HND / BSc'),
    RefOption('postgraduate', 'Postgraduate'),
    RefOption('other', 'Other'),
  ];

  /// The work question's answers (owner, 16 Oct, a proposal the API does
  /// not take yet): one sector, or Other in their own words.
  static const sectors = [
    RefOption('tech', 'Tech'),
    RefOption('finance', 'Banking & finance'),
    RefOption('retail_trade', 'Retail & trade'),
    RefOption('food_farming', 'Food & farming'),
    RefOption('health', 'Health'),
    RefOption('education', 'Education'),
    RefOption('media_creative', 'Media & creative'),
    RefOption('fashion_beauty', 'Fashion & beauty'),
    RefOption('transport_logistics', 'Transport & logistics'),
    RefOption('oil_gas_power', 'Oil, gas & power'),
    RefOption('public_sector', 'Government & NGOs'),
    RefOption('other', 'Other'),
  ];

  static const interests = [
    RefOption('tech_gadgets', 'Technology & gadgets'),
    RefOption('business_entrepreneurship', 'Business & entrepreneurship'),
    RefOption('marketing_advertising', 'Marketing & advertising'),
    RefOption('product_design_innovation', 'Product design & innovation'),
    RefOption('finance_fintech', 'Finance & fintech'),
    RefOption('agriculture_food', 'Agriculture & food'),
    RefOption('education', 'Education'),
    RefOption('health_wellness', 'Health & wellness'),
    RefOption('energy_environment', 'Energy & environment'),
    RefOption('fashion_lifestyle', 'Fashion & lifestyle'),
    RefOption('entertainment_social_media', 'Entertainment & social media'),
    RefOption('government_public_services', 'Government & public services'),
    RefOption('other', 'Other'),
  ];

  /// Provisional until the product supplies its own list. Capital first,
  /// then A to Z. Fact-checked against public sources on 3 Oct 2026.
  static Map<String, List<String>> get cities =>
      GeneratedReference.nigerianCities;

  static Map<String, String> get countries => GeneratedReference.countries;

  static Map<String, Map<String, String>> get regions =>
      GeneratedReference.regions;

  static List<Map<String, String?>> get institutions =>
      GeneratedReference.institutions;

  /// Other spellings people type for a listed city.
  static const cityAlternates = <String, List<String>>{
    'Saki': ['Shaki'],
    'Kishi': ['Kisi'],
    'Ogbomoso': ['Ogbomosho'],
    'Osogbo': ['Oshogbo'],
    'Ilesa': ['Ilesha'],
    'Sagamu': ['Shagamu'],
    'Ilishan-Remo': ['Ilisan-Remo'],
    'Patigi': ['Pategi'],
    'Gwarinpa': ['Gwarimpa'],
    'Dambatta': ['Danbatta'],
    'Tsafe': ['Chafe'],
    'Ile-Ife': ['Ife'],
    'Festac Town': ['FESTAC'],
    'Shomolu': ['Somolu'],
    'Ogwashi-Uku': ['Ogwashi-Ukwu'],
    'Efon-Alaaye': ['Efon-Alaye'],
    'Yauri': ['Yelwa'],
  };
}
