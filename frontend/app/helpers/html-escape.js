import { helper } from '@ember/component/helper';

import htmlEscapeUtil from 'freshservice/utils/html-escape';

export default helper(function htmlEscape(params) {
  return htmlEscapeUtil(params[0]);
});
