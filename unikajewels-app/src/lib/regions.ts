export interface Language {
  code: string;
  name: string;
  nativeName: string;
}

export interface Region {
  code: string;
  name: string;
  flag: string;
  currency: string;
  currencySymbol: string;
  /** How many units of this currency equal 1 INR (approximate) */
  rateFromINR: number;
  languages: Language[];
  occasions: string[];
}

export const REGIONS: Region[] = [
  {
    code: "IN",
    name: "India",
    flag: "🇮🇳",
    currency: "INR",
    currencySymbol: "₹",
    rateFromINR: 1,
    languages: [
      { code: "en", name: "English",   nativeName: "English"    },
      { code: "hi", name: "Hindi",     nativeName: "हिंदी"       },
      { code: "gu", name: "Gujarati",  nativeName: "ગુજરાતી"    },
      { code: "ta", name: "Tamil",     nativeName: "தமிழ்"       },
      { code: "te", name: "Telugu",    nativeName: "తెలుగు"     },
      { code: "bn", name: "Bengali",   nativeName: "বাংলা"       },
      { code: "mr", name: "Marathi",   nativeName: "मराठी"       },
      { code: "kn", name: "Kannada",   nativeName: "ಕನ್ನಡ"      },
    ],
    occasions: [
      "Wedding", "Engagement", "Diwali", "Navratri", "Karwa Chauth",
      "Durga Puja", "Eid", "Onam", "Pongal", "Holi",
      "Anniversary", "Birthday",
    ],
  },
  {
    code: "AE",
    name: "UAE",
    flag: "🇦🇪",
    currency: "AED",
    currencySymbol: "AED",
    rateFromINR: 0.044,
    languages: [
      { code: "en", name: "English", nativeName: "English" },
      { code: "ar", name: "Arabic",  nativeName: "عربي"     },
    ],
    occasions: [
      "Wedding", "Engagement", "Eid al-Fitr", "Eid al-Adha",
      "UAE National Day", "Anniversary", "Birthday",
    ],
  },
  {
    code: "US",
    name: "United States",
    flag: "🇺🇸",
    currency: "USD",
    currencySymbol: "$",
    rateFromINR: 0.012,
    languages: [
      { code: "en", name: "English", nativeName: "English" },
    ],
    occasions: [
      "Wedding", "Anniversary", "Valentine's Day", "Mother's Day",
      "Christmas", "Birthday", "Graduation", "Thanksgiving",
    ],
  },
  {
    code: "GB",
    name: "United Kingdom",
    flag: "🇬🇧",
    currency: "GBP",
    currencySymbol: "£",
    rateFromINR: 0.0095,
    languages: [
      { code: "en", name: "English", nativeName: "English" },
    ],
    occasions: [
      "Wedding", "Anniversary", "Valentine's Day", "Mother's Day",
      "Christmas", "Birthday", "Graduation",
    ],
  },
  {
    code: "SG",
    name: "Singapore",
    flag: "🇸🇬",
    currency: "SGD",
    currencySymbol: "S$",
    rateFromINR: 0.016,
    languages: [
      { code: "en", name: "English", nativeName: "English" },
      { code: "zh", name: "Chinese", nativeName: "中文"      },
      { code: "ta", name: "Tamil",   nativeName: "தமிழ்"    },
    ],
    occasions: [
      "Wedding", "Engagement", "Chinese New Year", "Deepavali",
      "Eid", "Anniversary", "Birthday",
    ],
  },
  {
    code: "AU",
    name: "Australia",
    flag: "🇦🇺",
    currency: "AUD",
    currencySymbol: "A$",
    rateFromINR: 0.018,
    languages: [
      { code: "en", name: "English", nativeName: "English" },
    ],
    occasions: [
      "Wedding", "Anniversary", "Valentine's Day", "Mother's Day",
      "Christmas", "Birthday", "Graduation",
    ],
  },
  {
    code: "CA",
    name: "Canada",
    flag: "🇨🇦",
    currency: "CAD",
    currencySymbol: "C$",
    rateFromINR: 0.016,
    languages: [
      { code: "en", name: "English", nativeName: "English"    },
      { code: "fr", name: "French",  nativeName: "Français"   },
    ],
    occasions: [
      "Wedding", "Anniversary", "Valentine's Day", "Mother's Day",
      "Christmas", "Birthday", "Graduation",
    ],
  },
  {
    code: "DE",
    name: "Germany",
    flag: "🇩🇪",
    currency: "EUR",
    currencySymbol: "€",
    rateFromINR: 0.011,
    languages: [
      { code: "de", name: "German",  nativeName: "Deutsch"  },
      { code: "en", name: "English", nativeName: "English"  },
    ],
    occasions: [
      "Wedding", "Anniversary", "Valentine's Day", "Mother's Day",
      "Christmas", "Birthday", "Graduation", "Oktoberfest",
    ],
  },
  {
    code: "FR",
    name: "France",
    flag: "🇫🇷",
    currency: "EUR",
    currencySymbol: "€",
    rateFromINR: 0.011,
    languages: [
      { code: "fr", name: "French",  nativeName: "Français" },
      { code: "en", name: "English", nativeName: "English"  },
    ],
    occasions: [
      "Wedding", "Anniversary", "Valentine's Day", "Mother's Day",
      "Christmas", "Birthday", "Graduation", "Bastille Day",
    ],
  },
  {
    code: "NL",
    name: "Netherlands",
    flag: "🇳🇱",
    currency: "EUR",
    currencySymbol: "€",
    rateFromINR: 0.011,
    languages: [
      { code: "nl", name: "Dutch",   nativeName: "Nederlands" },
      { code: "en", name: "English", nativeName: "English"    },
    ],
    occasions: [
      "Wedding", "Anniversary", "Valentine's Day", "Mother's Day",
      "Christmas", "Birthday", "Graduation", "King's Day",
    ],
  },
  {
    code: "IT",
    name: "Italy",
    flag: "🇮🇹",
    currency: "EUR",
    currencySymbol: "€",
    rateFromINR: 0.011,
    languages: [
      { code: "it", name: "Italian", nativeName: "Italiano" },
      { code: "en", name: "English", nativeName: "English"  },
    ],
    occasions: [
      "Wedding", "Anniversary", "Valentine's Day", "Mother's Day",
      "Christmas", "Birthday", "Graduation",
    ],
  },
  {
    code: "ES",
    name: "Spain",
    flag: "🇪🇸",
    currency: "EUR",
    currencySymbol: "€",
    rateFromINR: 0.011,
    languages: [
      { code: "es", name: "Spanish", nativeName: "Español" },
      { code: "en", name: "English", nativeName: "English" },
    ],
    occasions: [
      "Wedding", "Anniversary", "Valentine's Day", "Mother's Day",
      "Christmas", "Birthday", "Graduation",
    ],
  },
];

export function getRegion(code: string): Region {
  return REGIONS.find((r) => r.code === code) ?? REGIONS[0];
}
