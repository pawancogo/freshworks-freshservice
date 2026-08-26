/* eslint-disable no-undef */
'use strict';

import InteractivityBeaconCheckRule from './rules/interactivity-beacon-checker-rule.mjs';

export default {
  name: 'custom-plugin',
  rules: {
    'check-interactivity-beacon': InteractivityBeaconCheckRule
  }
};
