import { helper } from '@ember/component/helper';
import { htmlSafe } from '@ember/template';
import htmlEscape from 'freshservice/utils/html-escape';

export default helper(function formattedSkill([intent, entities]) {
    return htmlSafe(
        `<span class="intent-section">${htmlEscape(intent)}</span> <span class="skill-divider divider"></span> ${htmlEscape(entities)}`
    );
});