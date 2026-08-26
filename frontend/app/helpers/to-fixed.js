import { helper } from "@ember/component/helper";

export function toFixed([value]) {
	return Number.parseFloat(value).toFixed(2);
}

export default helper(toFixed);
