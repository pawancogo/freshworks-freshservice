import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';

export default class AdditionalInfoCard extends Component {
	@service intl;
	@service store;
	@service moment;
	@service dateTimeFormats;
	@tracked additionalInfo = [];

	get customFormFields() {
		this.populateCustomFormFields();

		return this.additionalInfo;
	}

	populateCustomFormFields() {
		const clientCustomFields = this.args.model?.customFields?.toJSON();
		let result = [];

		this.args.customFormFields.forEach((field) => {
			let name = field.name.replace('cf_', '');
			let value = '';
			let hideViewMore = true;

			switch (field.dom_type) {
				case 'date':
					value = this.formatedDate(clientCustomFields?.[name]);
					break;
				case 'checkbox':
					value = this.intl.t(
						`fs.common.${clientCustomFields?.[name] ? 'yes' : 'no'}`
					);
					break;
				case 'dropdown_blank':
					value =
						field?.choices.find((choice) => {
							return choice.id === clientCustomFields?.[name];
						})?.name || '';
					break;
				case 'text':
				case 'paragraph':
					value = clientCustomFields?.[name] || '';
					hideViewMore = false;
					break;
				default:
					value = clientCustomFields?.[name] || '';
			}

			result.push({ ...field.toJSON(), name, value, hideViewMore });
		});

		this.additionalInfo = result;
	}

	formatedDate(dateString) {
		if (!dateString) {
			return '';
		}

		const dateFormat =
			this.dateTimeFormats.getFormat['dateWithoutDayFormatted'];
		return this.moment.moment(dateString).format(dateFormat);
	}

	get hasRightContainer() {
		return this.rightSectionCustomFormFields.length;
	}
}
