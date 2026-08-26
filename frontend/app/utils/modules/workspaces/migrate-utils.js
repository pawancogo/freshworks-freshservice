function getTranslationKeyForOperator(operator) {
	switch(operator) {
		case 'is_in_the_range':
		case 'is_greater_than':
			return 'fs.common.between';
		case 'is_in':
			return 'fs.oncall_schedule.ep.show.condition.operators.includes';
		default:
			return`fs.oncall_schedule.ep.show.condition.operators.${operator}`;
	}
}

export {
	getTranslationKeyForOperator,
}
