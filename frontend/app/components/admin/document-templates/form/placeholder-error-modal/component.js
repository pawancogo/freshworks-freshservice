import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import {
	PLACEHOLDER_INVALID_CHARACTERS,
	PLACEHOLDER_CHARACTERS_LIMIT_EXCEEDED,
	PLACEHOLDER_ERROR_CONFIG,
	ALL_PLACEHOLDER_ERROR,
	SPECIAL_PLACEHOLDER_ERROR,
	LIMIT_PLACEHOLDER_ERROR
} from 'freshservice/constants/admin/document-templates/form';

export default class AdminDocumentTemplatesFormPlaceholderErrorModalComponent extends Component {
	@service intl;

	@tracked hasSpecialCharInPlaceholder;
	@tracked isPlaceholderCharLimitExceeded;
	@tracked errorPlaceholders;

	placeholderErrorData = {};

	get placeholderErrorType() {
		if (this.hasSpecialCharInPlaceholder && this.isPlaceholderCharLimitExceeded) {
			return ALL_PLACEHOLDER_ERROR;
		} else if (this.hasSpecialCharInPlaceholder) {
			return SPECIAL_PLACEHOLDER_ERROR;
		} else {
			return LIMIT_PLACEHOLDER_ERROR;
		}
	}

	get placeholderErrorText() {
		let { errorKey, singleErrorKey, errorDescKey } = PLACEHOLDER_ERROR_CONFIG[this.placeholderErrorType] || {};
		const isPlaceholderLimitError = this.placeholderErrorType === LIMIT_PLACEHOLDER_ERROR;
		let params = {};

		if(isPlaceholderLimitError) {
			errorKey = this.errorPlaceholders.length === 1 ? singleErrorKey : errorKey;
			params = { placeholder_count: this.errorPlaceholders.length };
		}

		return {
			error: this.intl.t(errorKey, params),
			errorDesc: this.intl.t(errorDescKey)
		};
	}

	constructor() {
		super(...arguments);
		this.handlePlaceholderErrors();
	}

	handlePlaceholderErrors() {
		// Build placeholderErrorData
		this.placeholderErrorData = Object.fromEntries(
			this.args.placeholderError.map(({ code, details }) => [code, details])
		);

		// Set flags
		this.hasSpecialCharInPlaceholder = !!this.placeholderErrorData[PLACEHOLDER_INVALID_CHARACTERS];
		this.isPlaceholderCharLimitExceeded = !!this.placeholderErrorData[PLACEHOLDER_CHARACTERS_LIMIT_EXCEEDED];

		// Set error placeholders
		const { codes } = PLACEHOLDER_ERROR_CONFIG[this.placeholderErrorType] || { codes: [] };
		this.errorPlaceholders = [
			...new Set(codes.flatMap(code => this.placeholderErrorData[code] || []))
		];
	}
}
