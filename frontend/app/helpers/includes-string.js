import { helper } from '@ember/component/helper';

function includesString([text, word]) {
  return text.includes(word);
}

export default helper(includesString);
