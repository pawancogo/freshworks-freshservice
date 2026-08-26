import Helper from '@ember/component/helper';

export default class FormatCurrency extends Helper {

	compute(params) {
		const [value, separator] = params;
		const formatedValue = parseFloat(value).toFixed(2);
		return separator === ',' ? formatedValue.replace('.', separator) : formatedValue;
	}

}
