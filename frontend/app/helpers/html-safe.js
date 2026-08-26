import { helper } from '@ember/component/helper';
import { htmlSafe } from '@ember/template';

export function HtmlSafe(params) {
	return htmlSafe(params);
}

export default helper(HtmlSafe);