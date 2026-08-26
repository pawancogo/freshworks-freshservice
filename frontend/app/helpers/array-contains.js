/*
* Template helper to check if a value is present in an array
*/
import { helper } from '@ember/component/helper';

export function arrayContains([array, value]) {
  return Array.isArray(array) && array.includes(value);
}

export default helper(arrayContains);
