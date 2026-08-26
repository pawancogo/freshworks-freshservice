import { helper } from '@ember/component/helper';
import { isNone } from '@ember/utils';

export function IfExist(params) {
  const [value, defaultVal] = params;
  return isNone(value) 
    ? (defaultVal || "") 
    : value;
}

export default helper(IfExist);