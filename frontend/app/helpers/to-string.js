import { helper } from '@ember/component/helper';

function toString([value]) {
	return value ? String(value) : '';
}

export default helper(toString);
