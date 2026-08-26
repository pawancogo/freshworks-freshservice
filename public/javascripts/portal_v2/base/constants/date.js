//Date Constants
var FS_DATE_FORMATS = {
  'non_us': {
    fullDateTimeAt: {
      '12h': 'ddd, d MMM yyyy h:mm:ss tt',
      '24h': 'ddd, d MMM yyyy HH:mm:ss',
      'notime': 'ddd, d MMM yyyy'
    },
    dateTimeWithoutYearAt: {
      '12h': 'ddd, d MMM h:mm:ss tt',
      '24h': 'ddd, d MMM HH:mm:ss',
      'notime': 'ddd, d MMM'
    },
    dateTimeWithoutSecsAt: {
      '12h': 'ddd, d MMM yyyy h:mm tt',
      '24h': 'ddd, d MMM yyyy HH:mm',
      'notime': 'ddd, d MMM yyyy'
    },
    dateTimeWithoutSecsAndYearAt: {
      '12h': 'ddd, d MMM h:mm tt',
      '24h': 'ddd, d MMM HH:mm',
      'notime': 'ddd, d MMM'
    }
  },
  'us': {
    fullDateTimeAt: {
      '12h': 'ddd, MMM d yyyy h:mm:ss tt',
      '24h': 'ddd, MMM d yyyy HH:mm:ss',
      'notime': 'ddd, MMM d yyyy'
    },
    dateTimeWithoutYearAt: {
      '12h': 'ddd, MMM d h:mm:ss tt',
      '24h': 'ddd, MMM d HH:mm:ss',
      'notime': 'ddd, MMM d'
    },
    dateTimeWithoutSecsAt: {
      '12h': 'ddd, MMM d yyyy h:mm tt',
      '24h': 'ddd, MMM d yyyy HH:mm',
      'notime': 'ddd, MMM d yyyy'
    },
    dateTimeWithoutSecsAndYearAt: {
      '12h': 'ddd, MMM d h:mm tt',
      '24h': 'ddd, MMM d HH:mm',
      'notime': 'ddd, MMM d'
    }
  },
  'japan': {
    fullDateTimeAt: {
      '12h': 'ddd, yyyy MMM d h:mm:ss tt',
      '24h': 'ddd, yyyy MMM d HH:mm:ss',
      'notime': 'ddd, yyyy MMM d'
    },
    dateTimeWithoutYearAt: {
      '12h': 'ddd, MMM d h:mm:ss tt',
      '24h': 'ddd, MMM d HH:mm:ss',
      'notime': 'ddd, MMM d'
    },
    dateTimeWithoutSecsAt: {
      '12h': 'ddd, yyyy MMM d h:mm tt',
      '24h': 'ddd, yyyy MMM d HH:mm',
      'notime': 'ddd, yyyy MMM d'
    },
    dateTimeWithoutSecsAndYearAt: {
      '12h': 'ddd, MMM d h:mm tt',
      '24h': 'ddd, MMM d HH:mm',
      'notime': 'ddd, MMM d'
    }
  }
};