import { Factory, trait, association } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	id(i) {
		return ++i;
	},
	name() {
		return faker.name.firstName();
	},
	domain() {
		return faker.internet.domainWord();
	},
	private() {
		return false;
	},

	afterCreate(statusPage, server) {
		let emailConfig = server.schema.emailConfigs.first();
		if (!emailConfig) {
			emailConfig = server.create('email-config');
		}
		statusPage.update({
			emailConfig
		})
	},

	//TODO:ITOM:Fix error when using withLogo trait
	withLogo: trait({
		afterCreate(statusPage) {
			if (!statusPage.logo) {
				statusPage.update({
					logo: association()
				})
			}
		}
	}),

	//TODO:ITOM:Fix error when using withFavicon trait
	withFavicon: trait({
		afterCreate(statusPage) {
			if (!statusPage.favicon) {
				statusPage.update({
					favicon: association()
				})
			}
		}
	}),

	withSettings: trait({
		afterCreate(statusPage) {
			statusPage.update({
				settings: {
					login_policy: {
						entrypoint_id: `${faker.random.number()}`,
						name: faker.name.firstName(),
						url: faker.internet.url()
					},
					reply_email: {
						 verified_email: faker.internet.email(),
						 reply_email: faker.internet.email(),
						 verified_type: 'custom'
					},
					top_status_message: faker.random.word(),
					show_rss: false,
					show_title: false,
					show_email_unsubscribe: true,
					support: {
						portal_url: faker.internet.domainName(),
						report_problem_url: faker.internet.domainName(),
						phone_number: faker.phone.phoneNumber('+919#########')
					},
					copyright_disclaimer: faker.random.word(),
					custom_domain_settings: {},
					headers: [{
						label: faker.name.firstName(),
						url: faker.internet.url()
					}],
					footers: [{
						label: faker.name.firstName(),
						url: faker.internet.url()
					}],
					seo_meta: {
						title: faker.random.word(),
						keywords: faker.random.word(),
						description: faker.lorem.sentence(10)
					},
					google_analytics_tracking_id: faker.random.number(),
					brand_identity: {
						base_font: 'System Font Stack',
						base_color: '#FFFFFF',
						link_color: '#FFFFFF',
						heading_font: 'System Font Stack',
						body_bg_color: '#FFFFFF',
						divider_color: '#FFFFFF',
						heading_color: '#FFFFFF',
						secondary_font: 'System Font Stack',
						button_bg_color: '#FFFFFF',
						footer_bg_color: '#FFFFFF',
						header_bg_color: '#FFFFFF',
						secondary_color: '#FFFFFF',
						link_hover_color: '#FFFFFF',
						tab_active_color: '#FFFFFF',
						tab_inactive_color: '#FFFFFF',
						tab_active_bg_color: '#FFFFFF',
						tab_inactive_bg_color: '#FFFFFF'
					},
					ip_ranges: [{
						start: faker.internet.ip(),
						end: faker.internet.ip()
					}],
					internal_email_domains: [],
					restrict_to_internal_users: false
				}
			})
		}
	}),

	// creating components with a service group and 2 services
	withComponents: trait({
		afterCreate(statusPage, server) {
			const statusGroup = server.create('status-group', 'withComponents');
			const statusServices = server.createList('status-service', 2);
			statusPage.update({
				components: [statusGroup, ...statusServices]
			})
		}
	}),

	withEmptyComponents: trait({
		afterCreate(statusPage) {
			statusPage.update({
				components: []
			})
		}
	})

});
