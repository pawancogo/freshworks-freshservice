import { helper } from '@ember/component/helper';
import { unescapeHTMLEntities } from 'freshservice/utils/common';
import DOMPurify from 'dompurify';

export function unescapeAndSanitize([string, config={}]) {
    return DOMPurify.sanitize(unescapeHTMLEntities(string), {IN_PLACE: true, ...config});
}

export default helper(unescapeAndSanitize);
