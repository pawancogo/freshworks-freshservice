import { helper } from '@ember/component/helper';
import { isPresent } from '@ember/utils';

export function addDefaultDoubleDash(params/* , hash*/) {
  return isPresent(params[0]) || (params[0] === 0)
    ? params
    : '--';
}

export default helper(addDefaultDoubleDash);
