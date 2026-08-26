import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class EmailFieldsComponent extends Component {
	@service intl;

	hintConfig = {};
	newFormSchema;

	constructor() {
		super(...arguments);
		this.prepareExtraFormSchemaEnhancements();
	}

	prepareExtraFormSchemaEnhancements() {
		// Note: A default client should be associated with no portal, and user should not be able to map it to a portal.
		const isDefaultClient = this.args?.model?.isDefaultClient;
		const portal = this.args?.model?.portal;
		const hasWarningLabel = this.args.isEditMode && !isDefaultClient;

		let isClientWithDedicatedDefaultPortal = false;
		if (portal) {
			const isDefaultPortal = portal.mainPortal;
			const isDedicatedPortal = portal.workspacesCount === 1;
			isClientWithDedicatedDefaultPortal = isDefaultPortal && isDedicatedPortal;

			if (this.args.isEditMode && isClientWithDedicatedDefaultPortal) {
				this.args.model.set('portal__warning', {
					iconClass: 'fill-color-semantic',
					type: 'info',
					messages: [
						this.intl.t(
							'fs.clients.map_support_portal.default_portal_mapped_info',
							{
								name: portal.name,
							}
						),
					],
				});
			}
		}

		const isMapSupportDisabled =
			this.args.isEditMode &&
			(isDefaultClient || isClientWithDedicatedDefaultPortal);
		const isEmailDomainFieldDisabled = this.args.isEditMode && isDefaultClient;
		const formSchema = this.args.formSchema;

		this.hintConfig[formSchema.fields[0].name] =
			'ui-components/form-fields/form-hint';
		this.hintConfig[formSchema.fields[1].name] =
			'ui-components/form-fields/form-hint';

		const newFormSchemaFields = [
			{
				...formSchema.fields[0],
				editable: !isEmailDomainFieldDisabled,
				hint: {
					helpText: this.intl.t('fs.clients.email_domains.add_email_domain_help_text'),
					renderAsPlainText: true,
				},
				fieldOptions: {
					...formSchema.fields[0].fieldOptions,
					hintPosition: 'bottom',
				}
			},
			{
				name: 'map-support-portal-section',
				inputType: 'render-component',
				position: 2,
				fieldOptions: {
					componentPath:
						'module-clients/new/email-fields/map-support-portal-section',
				},
				fields: [
					{
						...formSchema.fields[1],
						editable: !isMapSupportDisabled,
						hint: {
							helpText: this.intl.t('fs.clients.map_support_portal.help_text'),
							renderAsPlainText: true,
						},
						fieldOptions: {
							...formSchema.fields[1].fieldOptions,
							hintPosition: 'bottom',
							allowClear: !this.args?.model?.isMSPClient
						},
					},
					...(hasWarningLabel
						? [
								{
									name: 'warning_label',
									position: null,
									inputType: 'render-component',
									fieldOptions: {
										componentPath:
											'module-clients/new/email-fields/map-support-message',
									},
								},
						  ]
						: []),
				],
			},
		];
		formSchema.fields = newFormSchemaFields;
		this.newFormSchema = formSchema;
	}
}
