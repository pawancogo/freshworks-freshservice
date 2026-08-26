import { helper } from '@ember/component/helper';

import htmlSanitizeUtil from 'freshservice/utils/html-sanitize';

export default helper(function htmlSanitize(params, hash = {}) {
	return htmlSanitizeUtil(params[0], hash);
});
