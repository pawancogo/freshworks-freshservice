import EmberObject from '@ember/object';
import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import { getMinDate, getMaxDate } from 'freshservice/constants/date-time';

export default class InstanceManagementConfigSetsConfigurationsFilterComponent extends Component {
	@service intl;
	@service currentUser;
	@service agentsGroups;
	@service flashMessages;
	@service currentAccount;

	dateFormat = helpdeskDateFormats[this.currentAccount.dateFormat];

	@tracked modelSchema = EmberObject.create(this.args.filterData);
	@tracked formSchema = {
		name: 'Configurations filter form',
		fields: [
			{
				name: 'updated_by',
				label: this.intl.t('fs.common.last_updated_by'),
				inputType: 'multi-select-dropdown-field',
				allowNull: false,
				editable: true,
				optionLabelPath: 'name',
				optionValuePath: 'id',
				placeholder: this.intl.t('fs.common.requester_name_or_email'),
				fieldOptions: { allowClear: true },
				renderInPlace: true,
				getChoices: this.agentsGroups.agents
			},
			{
				name: 'updated_at',
				label: this.intl.t('fs.common.last_updated_date'),
				inputType: 'power-select-dependent-field',
				renderInPlace: true,
				editable: true,
				optionValuePath: 'id',
				optionLabelPath: 'label',
				placeholder: this.intl.t('fs.common.date.time_period'),
				getChoices: [
					{ id: '-1', label: this.intl.t('fs.common.any') },
					{ id: '5', label: this.intl.t('fs.common.date.within_five_minutes') },
					{ id: '15', label: this.intl.t('fs.common.date.within_fifteen_minutes') },
					{ id: '30', label: this.intl.t('fs.common.date.within_thirty_minutes') },
					{ id: '60', label: this.intl.t('fs.common.date.within_one_hour') },
					{ id: '240', label: this.intl.t('fs.common.date.within_four_hours') },
					{ id: '720', label: this.intl.t('fs.common.date.within_twelve_hours') },
					{ id: '1440', label: this.intl.t('fs.common.date.within_twentyfour_hours') },
					{ id: 'today', label: this.intl.t('fs.common.date.today') },
					{ id: 'yesterday', label: this.intl.t('fs.common.date.yesterday') },
					{ id: 'week', label: this.intl.t('fs.common.date.this_week') },
					{ id: 'month', label: this.intl.t('fs.common.date.this_month') },
					{ id: 'two_months', label: this.intl.t('fs.common.date.last_two_months') },
					{ id: 'six_months', label: this.intl.t('fs.common.date.last_six_months') },
					{ id: 'created_at_time_period', label: this.intl.t('fs.common.date.time_period'), dependentIds: { field: ['created_at_date_range'] }}
				],
				fields: [{
					id: 'created_at_date_range',
					label: this.intl.t('fs.common.choose_range'),
					placeholder: `${this.dateFormat} - ${this.dateFormat}`,
					name: 'created_at_date_range',
					editable: true,
					inputType: 'date-range-field',
					fieldOptions: {
						allowClear: false,
						positionClass: 'repositionfor-sidebar',
						translations: {
							cancel: this.intl.t('fs.common.cancel'),
							update: this.intl.t('fs.common.update'),
							clear: this.intl.t('fs.common.clear'),
							month: this.intl.t('fs.common.month'),
							year: this.intl.t('fs.common.year')
						},
						dateFormat: this.dateFormat,
						minDate: getMinDate(2011),
						maxDate: getMaxDate(),
						defaultValue: {
							from: this.currentUser.moment.moment().subtract(1, 'months').startOf('day').locale('en').toISOString(),
							to: this.currentUser.moment.moment().startOf('day').locale('en').toISOString()
						}
					},
					fields: [
						{
							name: 'from',
							fieldOptions : { isFromDate : true },
							fields: []
						},
						{
							name: 'to',
							fieldOptions : { isFromDate : false },
							fields: []
						}
					]
				}]
			}
		]
	}

	constructor() {
		super(...arguments);
	}

	@action
	update(model, property, value){
		model.set(property, value);
	}

	@action
	resetFilter(){
		this.modelSchema.setProperties({
			'updatedBy': null,
			'updatedAt': null
		});
	}

	@action
	closeFilter(){
		this.args.closeModal();
	}

	@action
	applyFilter(){
		const filterData = this.modelSchema.getProperties(['updatedBy', 'updatedAt', 'createdAtDateRange']);
		this.args.applyFilter(filterData);
	}
}
