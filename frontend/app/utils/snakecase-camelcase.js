import { typeOf, isEmpty } from '@ember/utils';
import { camelize } from '@ember/string';

export default function snakecaseCamelcase(input, deep = false) {
  return Object.keys(input).reduce(function(newObj, key) {
    let val = input[key];
    let newVal = (deep && !isEmpty(val) && typeOf(val) === 'object') ? snakecaseCamelcase(val, true) : val;
    newObj[camelize(key)] = newVal;
    return newObj;
  }, {});
}
