const EURO_REGIONS = new Set([
  'AT', 'BE', 'CY', 'DE', 'EE', 'ES', 'FI', 'FR', 'GR', 'HR', 'IE',
  'IT', 'LT', 'LU', 'LV', 'MT', 'NL', 'PT', 'SI', 'SK',
]);

const EURO_TIME_ZONES = new Set([
  'Europe/Amsterdam', 'Europe/Athens', 'Europe/Berlin', 'Europe/Bratislava',
  'Europe/Brussels', 'Europe/Dublin', 'Europe/Helsinki', 'Europe/Lisbon',
  'Europe/Ljubljana', 'Europe/Luxembourg', 'Europe/Madrid', 'Europe/Malta',
  'Europe/Paris', 'Europe/Riga', 'Europe/Rome', 'Europe/Tallinn',
  'Europe/Vienna', 'Europe/Vilnius', 'Europe/Zagreb',
]);

const currencyForRegion = (region) => {
  const normalized = region?.toUpperCase();
  if (normalized === 'IN') return 'INR';
  if (normalized === 'JP') return 'JPY';
  if (normalized === 'GB') return 'GBP';
  if (EURO_REGIONS.has(normalized)) return 'EUR';
  return null;
};

const currencyForTimeZone = (timeZone) => {
  if (timeZone === 'Asia/Kolkata' || timeZone === 'Asia/Calcutta') return 'INR';
  if (timeZone === 'Asia/Tokyo') return 'JPY';
  if (timeZone === 'Europe/London') return 'GBP';
  if (EURO_TIME_ZONES.has(timeZone)) return 'EUR';
  return null;
};

const regionForLanguage = (language) => {
  if (!language) return null;
  try {
    return new Intl.Locale(language).region ?? null;
  } catch {
    return language.split(/[-_]/)[1]?.toUpperCase() ?? null;
  }
};

/**
 * Detect the most useful storefront currency without making a network request.
 * Timezone comes first because language is a preference, not a location: an
 * Indian Mac commonly uses en-GB while Stripe correctly locates it in India.
 */
export const detectCurrency = ({ languages = [], timeZone = '' } = {}) => {
  const timeZoneCurrency = currencyForTimeZone(timeZone);
  if (timeZoneCurrency) return timeZoneCurrency;

  for (const language of languages) {
    const languageCurrency = currencyForRegion(regionForLanguage(language));
    if (languageCurrency) return languageCurrency;
  }

  return 'USD';
};

export const PRICES = {
    USD: { base: '$7.77', sup: '$11.11' },
    EUR: { base: '€7.77', sup: '€11.11' },
    GBP: { base: '£7.77', sup: '£11.11' },
    JPY: { base: '¥777', sup: '¥1,111' },
    INR: { base: '₹201', sup: '₹501' },
  };
