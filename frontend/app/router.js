import EmberRouter from '@ember/routing/router';
import config from 'freshservice/config/environment';
import { openUrlInPjax } from 'freshservice/utils/common';
import ENV from "freshservice/config/environment";

export default class Router extends EmberRouter {
    location = config.locationType;

    /**
     * set rootURL based on location pathname
     *
     * sample pathname
     * - default (without workspace) '/a/admin/custom_objects' (rootUrl will be '/a/')
     * - with workspace '/ws/56/a/admin/custom_objects' (rootUrl will be '/ws/56/a/')
     *
     * Split using /a/ (ENV.rootURL) and concat with the preceding path to frame workspace path (fallback is the Default path)
     * Workspace validation and redirection are handled in individual router using utils/workspace methods
     */
    rootURL = `${window.location.pathname.split(ENV.rootURL)[0]}${ENV.rootURL}`;

    /**
     * handleUrl
     *
     * @description
     * 	- To be updated (remove from list) when each of the legacy module specified, is Ember migrated.
     *  - Issue : whenever we transit from legacy to ember page and moving back to legacy page with browser back button,
     * 						ember callback method will be triggered and 404 error will be thrown. !!
     * 	- Eg. Ember list -> details(legacy) -> click any tabs -> Ember list(Pjax) -> browser back button and repeat step.
     *
     * @param {string} url: rootURL (`/a/`) trimmed url path ( actual url '/a/tickets' will be received here as `/tickets` )
     * @returns transition url string
     */
    handleURL(url) {

        // Checking for non-ember module urls
        const LEGACY_PCR_MODULE_URL_PATHS = ['/itil/releases', '/itil/changes', '/itil/problems'];
        const LEGACY_URL_PATHS = ['/helpdesk/', ...LEGACY_PCR_MODULE_URL_PATHS];
        const isLegacyUrl = LEGACY_URL_PATHS.some((path) => url.includes(path));

        if (isLegacyUrl) {

            // We want reset router method for list but it should not redirect the page using pjax.
            // Adding this to avoid pjax loading for list pages of TPCR modules with or without saved filters
            const LEGACY_MODULE_URL_PATHS = ['/helpdesk/tickets', ...LEGACY_PCR_MODULE_URL_PATHS];

            if (!(LEGACY_MODULE_URL_PATHS.includes(url) || url.includes('/filter/') || url.includes('/view/'))) {
                openUrlInPjax(url);
            }

            return super.reset();

        } else {
            return super.handleURL(url);
        }
    }
}

Router.map(function () {
    // Module: Dashboards
    this.route('dashboard', function() {
        this.route('index', { path: '/' });
        this.route('show', { path: '/:dashboard_id' });
        this.route('new');
        this.route('edit', { path: '/:dashboard_id/edit' });
        this.route('announcement', { path: 'announcements/:id' });
    });

    // Module: Dashboards - Quest
    this.route('quest', function() {
        this.route('index', { path: '/' });
    });

    // Module: Dashboards - Leaderboard
    this.route('leaderboard', function() {
        this.route('agents');
        this.route('groups');
    });

    this.route('knowledge-insights', function() {
        this.route('index', { path: '/' });
    });

    // Module: Solutions
    this.route('solutions', function () {

        /* content with sidebar routes */
        this.route('index', { path: '/' }, function () {
            this.route('approvals');
            this.route('all_articles', { path: '/articles/filters/:filter_type' });
            this.route('insights');
            this.route('articles-to-review');
            this.route('article-templates', { path: '/templates' });
            this.route('categories', function () {
                this.route('index', { path: '/:category_id' });
                this.route('folders', { path: '/:category_id/folders/:folder_id' });
            });
            this.route('trash');
        });
        this.route('cues', function() {
            this.route('show', { path: '/:cue_id' });
        });

        /* no sidebar routes */
        this.route('articles', function () {
            this.route('show', { path: '/:article_id' });
            this.route('edit', { path: '/:article_id/edit' });
            this.route('new');
            this.route('versions', { path: '/:article_id/versions' });
        });
    });

    // Module: Assets
    this.route('assets', function () {
        this.route('relationship-map', { path: '/:asset_id/relationship-map' }, function () {
        });
        this.route('associate-asset', { path: 'associate' })
    });

    // Module: Schedule maintenance window
    this.route('schedule-maintenance');

    // Route: Iframe in change legacy page
    this.route('change-legacy');

    // Module: SAM
    this.route('sam', { path: 'applications' }, function () {
        this.route('relationship-map', {path: '/:sam_id/relationship-map'});
        this.route('show', { path: '/:sam_id' }, function () {
            this.route('application-user', { path: '/user' });
            this.route('overview');
            this.route('licenses');
            this.route('installations');
            this.route('relationships');
        });
        this.route('index', { path: '/' });
    });

    // Module: Cloud Assets
    this.route('cloud-assets', function() {
        this.route('view', function() {
            this.route('index', { path: '/' });
            this.route('show', { path: '/:view' });
        });
        this.route('take-action');
    });

    // Module: Admin
    this.route('admin', function () {

        // Admin - Alert Management System
        this.route('itom', function () {
            this.route('alert-rules', function () {
                this.route('new');
                this.route('show', { path: '/:rule_id' });
            });
            this.route('alert-grouping');
            this.route('alert-integrations', function() {
                this.route('sources', function () {
                    this.route('index', { path: '/' });
                });
                this.route('show', { path: '/:integration_id' });
                this.route('index', { path: '/' },function(){
                    this.route('activities',{path:'#activities'})
                });
                this.route('advanced-settings', {path: '/:integration_id/advanced-settings'});
                this.route('alert-payload', {path: '/:integration_id/alert-payload'});
                this.route('onboarding');
            })

            this.route('oncall-schedules', function () {
                this.route('show', { path: '/:schedule_id' }, function() {
									this.route('escalation-policies-list', { path: '#escalation-policies' });
                    this.route('escalation-policies', function() {
                        this.route('new');
                        this.route('clone', { path: '/:escalation_policy_id/clone' });
                        this.route('show', { path: '/:escalation_policy_id' });
                    });
                    this.route('shift', function () {
											this.route('new');
											this.route('show', { path: '/:shift_id/edit' });
											this.route('clone', { path: '/:shift_id/clone' });
										});
                })
            });
        });

        // Admin - Devops tools
        this.route('devops_tools', function () {
            this.route('index', { path: '/' });
            this.route('show', { path: '/:id' }, function() {
                this.route('recipe', { path: '#recipes' });
                this.route('edit', { path: '/recipe/:recipe_id' })
            })

        });

        // Admin - Business Objects
        this.route('business_objects', { path: '/custom_objects' }, function () {
            this.route('show', { path: '/:lego_id' });
            this.route('index', { path: '/' });
            this.route('new');
        });
        this.route('field_suggester', { path: '/ticket_field_suggester' });

        // Admin - Project Management (Integrations, configurations)
        this.route('project-management', function () {
            this.route('index', { path: '/*path' });
        });

        // Admin - Workload Management
        this.route('workload-management', function () {
                this.route('index', { path: '/' });
        });

        // Admin - Work Schedule
        this.route('work-schedules', function () {
                this.route('index', { path: '/' });
                this.route('new');
                this.route('edit', { path: '/:schedule_id/edit' });
        });

        // Admin - Cloud Management
        this.route('cloud-management', function() {
            this.route('index', {path: '/'});
        });

        // Admin - Discovery Hub
        this.route('discovery-hub', function() {
            this.route('index', { path: '/' });
        });

        // Module: Market Place
        this.route('marketplace', function () {
            this.route('apps', { path: '/gallery' }, function () {
                this.route('index', { path: '/' });
                //Used to handle redirect url from oauth native apps
                //this wildcard path matching will be parsed and will be used to load native app
                //config page in the iframe
                this.route('apps', { path: '/*' });
            });
        });

        this.route('email_configs', function() {
            this.route('dkim', function() {
                this.route('index', { path: '/' });
            });
        });

        this.route('recommended-features');

        this.route('explore-plan', function() {
            this.route('goal-selection');
            this.route('plan-comparison');
        });

        this.route('workspaces', function() {
          this.route('index', { path: '/' });
          this.route('edit', { path: '/:workspace_id/edit' });
          this.route('signup');
          this.route('migrate', function() {
            this.route('index', { path: '/' });
            this.route('config-sets', function(){
                this.route('index', { path: '/' });
                this.route('show', { path: '/:id' });
                this.route('review', { path: '/:id/review' });
            });
            this.route('tickets');
          });
        });

        this.route('roles', function() {
            this.route('index', { path: '/' });
            this.route('new');
            this.route('edit', { path: '/:role_id/edit' });
            this.route('clone', { path: '/:role_id/clone' });
        });

        this.route('account-mode', function() {
            this.route('index', { path: '/' });
        });

        this.route('data-archival');
        this.route('data-usage');
    this.route('collaborate', function(){
      this.route('show', {path: '/:app_key/show'});
    });

        // Module: Status page
        this.route('status-pages', function () {
            this.route('create');
            this.route('show', { path: '/:status_page_id' }, function () {
                this.route('manage-config');
                this.route('manage', function () {
                    this.route('services');
                });
                this.route('subscribers', function () {
                    this.route('new');
                    this.route('edit', { path: '/:id/edit' });
                    this.route('type', { path: '/:type' }, function () {
                        this.route('new');
                        this.route('edit', { path: '/:id/edit' });
                    });

                    this.route('settings');
                });
                this.route('customization', function() {
                    this.route('page-information');
                    this.route('email-settings');
                    this.route('page-branding');
                    this.route('custom-status');
                    this.route('advanced');
                });
                this.route('security-settings');
                this.route('embeds', function() {
                    this.route('list', function() {
                        this.route('badges');
                        this.route('widgets');
                    });
                    this.route('badges', function() {
                        this.route('new');
                        this.route('show', { path: '/:id' });
                    });
                    this.route('widgets', function() {
                        this.route('new');
                        this.route('show', { path: '/:id' });
                    });
                });
            });
        });

        this.route('document-templates', function() {
            this.route('index', {path: '/'});
            this.route('esign-settings');
            this.route('new');
            this.route('edit', { path: '/:document_template_id/edit' });
            this.route('preview', { path: '/:document_template_id/preview' });
        });

        this.route('freddy-configs', function(){
            this.route('index', { path: '/' });
        });

		this.route('freddy-features', function(){
			this.route('index', { path: '/' });
			this.route('field-suggester', { path: '/ticket-field-suggester' });
		});

        this.route('instance-management', { path: '/sandbox' }, function() {
            this.route('index', { path: '/' });
            this.route('config-sets', function() {
                this.route('index', { path: '/' });
                this.route('show', { path: '/:id' });
                this.route('review', { path: '/:id/review' });
            });
            this.route('sync-history', function(){
                this.route('index', {path: '/'});
            });
        });

        this.route('connector-apps', function(){
            this.route('index', { path: '/' });
            this.route('show', { path: '/:id' });
            this.route('not-found');    // This handles '/connector-apps/not-found/' path
            this.route('not-found', { path: '/*path' });    // This handles '/connector-apps/not-found/path1/path2' paths
        });

        this.route('msteams', function(){
            this.route('install');
            this.route('settings');
        })

        this.route('gchat', function(){
            this.route('install');
            this.route('settings');
        })

        this.route('slack', function(){
            this.route('install');
            this.route('settings');

        });

        this.route('surveys', function () {
            this.route('new');
            this.route('edit', { path: '/:survey_id/edit' });
        });

         // Module: Admin - Day pass
        this.route('day-passes', function() {
            this.route('index', { path: '/' });
        });

        this.route('post-incident-report-templates', function() {
            this.route('index', { path: '/'});
            this.route('edit', { path: '/:id/edit'});
            this.route('clone', { path: '/:id/clone'});
            this.route('new');
        });

        this.route('post-incident-reports', function () {
            this.route('manage', function () {
              this.route('templates');
              this.route('settings');
            });

            this.route('templates', function () {
              this.route('edit', { path: '/:id/edit' });
              this.route('clone', { path: '/:id/clone' });
              this.route('new');
            });
          });

        this.route('catalog-items', function() {
                this.route('manage-translation')
        });

        this.route('portals', function() {
            this.route('index', { path: '/'});
        });

				this.route('policies-rules', function() {
					this.route('index', { path: '/' });
					this.route('ticket-assignment-policy', function() {
						this.route('index', { path: '/' });
						this.route('new');
						this.route('edit', { path: '/:id/edit' });
					})
				})

  });
    // Module: IT Operation Management - Services
    this.route('services', function () {
        this.route('relationship-map', {path: '/:service_id/relationship-map'});
        this.route('potential-services');
        this.route('show', { path: '/:service_id' }, function() {
            this.route('alert-configurations', { path: '#alert-configurations' });
        });
        this.route('view', function() {
            this.route('index', { path: '/' });
            this.route('show', { path: '/:view' });
        });

    });

    // Module: Alert Management System
    this.route('alerts', function () {
        this.route('index', { path: '/' });
        this.route('show', { path: '/:alert_id' });
				this.route('view', function () {
					this.route('show', { path: '/:view' });
				});
    });

    // Module: Purchase Orders
    this.route('purchase_orders', function () {
        this.route('new');
        this.route('edit', { path: '/:purchase_order_id/edit' });
        this.route('show', { path: '/:po_id' });
    });

    this.route('projects', { path: '/project_management' }, function () {
        this.route('index', { path: '/' });
        this.route('new');
        this.route('not_found');
        this.route('boot', { path: '/*path' });
    });

    this.route('approvals', function() {
        this.route('index', { path: '/' });
    });

    // Module: Problem Management
    this.route('problems', function() {
      this.route('show', { path: '/:problem_id' });
      this.route('new');

      this.route('view', function () {
        this.route('index', { path: '/' });
        this.route('show', { path: '/:view' });
      });
    });

    // Module: Release Management
    this.route('releases', function() {
        this.route('show', { path: '/:release_id' });
        this.route('new');

        this.route('view', function () {
          this.route('index', { path: '/' });
          this.route('show', { path: '/:view' });
        });
      });

    // Module: Ticket Management
    this.route('tickets', function() {
        this.route('show', { path: '/:ticket_id' }, function() {
            this.route('post-incident-report', function() {
                this.route('show', {path:'/'})
                this.route('new');
                this.route('edit');
            });
            this.route('print');
        });

        this.route('view', function() {
            this.route('index', { path: '/' });
            this.route('show', { path: '/:view' });
        });

        this.route('new');
        this.route('major-incident', function () {
            this.route('new');
        });

        this.route('board', function() {
            this.route('show', { path: '/:board_id' });
        });
    });

    // Module: Change Management
    this.route('changes', function() {
        this.route('show', { path: '/:change_id' }, function() {
            this.route('print');
        });
        this.route('new');

        this.route('view', function () {
            this.route('index', { path: '/' });
            this.route('show', { path: '/:view' });
        });
    });

    // Module: New Service Request
    this.route('catalog', function() {
        this.route('request-items', function() {
            this.route('index', { path: '/' });
            this.route('show', { path: '/:item_id' });
            this.route('preview', { path: '/:item_id/preview' });
        });
    });

    // Module: workload management
    this.route('workload', function() {
        this.route('index', { path: '/' });
    });

    // calendar
    this.route('calendar', function() {
        this.route('index', { path: '/' });
        this.route('work');
    });

    // task dashboard
    this.route('tasks', function() {
        this.route('view', function() {
            this.route('show', { path: '/:view' });
        });
    });

    // Recommended Features
    this.route('recommended', function() {
        this.route('index', { path: '/' });
    });

    // Onboarding Personalisation
    this.route('onboarding', function() {
        this.route('index', { path: '/' });
    });

    // NOTE: This route is maintaining as temporary solution to fix the redirection issue
    // happening when the ember feature enables and the legacy code not get refreshed.
    this.route('redirect_to_old_dashboard', { path: '/helpdesk/dashboard' });

    this.route('portal-customise',{ path: 'portals/:portal_id/customise' }, function() {
        this.route('index', {path: '/'});
        this.route('designer', {path: '/:page'});
    });

		this.route('federated', function(){
			this.route('sharepoint', {path: '/sharepoint/edit'})
		})

    this.route('employees', function() {
        this.route('onboarding', { path: 'onboarding-requests' }, function() {
            this.route('view', function() {
                this.route('index', { path: '/' });
                this.route('show', { path: '/:view' });
            })
        });

        this.route('offboarding', { path: 'offboarding-requests' }, function() {
            this.route('view', function() {
                this.route('index', { path: '/' });
                this.route('show', { path: '/:view' });
            })
        });
    });

    this.route('journeys', function() {
        this.route('requests', function() {
            this.route('view', function() {
                this.route('index', { path: '/' });
                this.route('show', { path: '/:view' });
            });

            this.route('show', { path: '/:id' });
        });
        this.route('activities', function() {
            this.route('view', function() {
                this.route('index', { path: '/' });
                this.route('show', { path: '/:view' });
            });
        });
    });

    this.route('clients', function () {
        this.route('show', { path: '/:client_id' });
        this.route('view', function() {
            this.route('index', { path: '/'});
            this.route('show', { path: '/:view'});
        })
        this.route('new');
    });

    this.route('agents-skills', { path: 'agents/:id/skills' }, function() {
        this.route('associate');
    });

    this.route('post-incident-reports');

    this.route('redirect');

    // NOTE: Add fullpage error route here, like 404, 500 etc
    this.route('error-pages', function() {
        this.route('ca-access-denied'); // Connector apps access denied page
    });

    this.route('not-found', { path: '/*path' }); // Catch all other routes

    this.route('signup', function() {
        this.route('ws-setup');
    });

  this.route('freddy');

	this.route('change-details-devops', function() {
    this.route('list');
    this.route('new-and-more-modal');
  });

	this.route('request-time-off', function () {
		this.route('index', { path: '/' });
	});

	this.route('task-global-search-filter', function () {
		this.route('index', { path: '/' });
	});
});
