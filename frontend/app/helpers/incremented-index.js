import { helper } from '@ember/component/helper';

export default helper(function incrementedIndex([index]) {
  return index + 1;
});
