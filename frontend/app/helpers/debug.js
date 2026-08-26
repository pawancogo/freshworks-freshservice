/* eslint-disable no-console */
/* eslint-disable no-debugger */
import { helper } from '@ember/component/helper';

export default helper(function debug(params/*, hash*/) {
  debugger
  console.log(params);
  return params;
});
