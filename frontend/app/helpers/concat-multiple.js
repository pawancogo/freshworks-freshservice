import { helper } from '@ember/component/helper';

export default helper(function concatMultiple(params) {
  return params.join('');
});
