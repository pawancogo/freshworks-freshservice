import { helper } from '@ember/component/helper';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';

export default helper(function htmlUnescape(params) {
	return unEscapeSpecialChars(params[0]);
});
