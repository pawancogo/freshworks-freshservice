import { helper } from '@ember/component/helper';
import { isPresent } from '@ember/utils';

export function addDefaultDash(params/* , hash*/) {
  return isPresent(params[0]) || (params[0] === 0)
    ? params[0]
    : (params[1] || '-'); // params[1] => custom dash (ex: --)
}

export default helper(addDefaultDash);
