import { hbs } from "ember-cli-htmlbars";
import { getOwner } from "@ember/application";
import { on } from "@ember/object/evented";

const createStoreMock = () => {
	return on("init", async function () {
		const context = getOwner(this);
		const store = context.lookup("service:store");
		const router = context.lookup("service:router");

		this.set('showCancelDialog', true);

		router.transitionTo = function (routeName) {
			this.set('finalMessage', `Mocked transitionTo called with route: ${routeName}`);
			this.set('showCancelDialog', false);
		}.bind(this);

		const model = store.createRecord("change", {
			id: 4,
			subject: "Test Subject"
		});

		model.subject = 'hello';

		this.set('model', model);
		this.set('onCancel', () => {});
	});
};

export default {
	title: "ui-components/dirty-route-confirmation",
	component: "UiComponents::DirtyRouteConfirmation",
	parameters: {
		docs: {
			description: {
				component: "Component to handle dirty route confirmation. This component is responsible for managing the state of the form, handling route transitions, and showing a confirmation dialog if there are unsaved changes."
			}
		}
	}
};

export const DirtyRouteConfirmation = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				{{#if this.translationsLoaded}}
					{{#if this.finalMessage}}
						{{this.finalMessage}}
					{{/if}}
						{{#if this.model.subject}}
							<div>Title value before route transition</div><br>
							<div>Title : {{this.model.subject}}</div>
						{{else}}
							<div>Title value after route transition is empty</div><br>
							<div>Title : {{this.model.subject}}</div>
						{{/if}}
						<UiComponents::DirtyRouteConfirmation
							@toggleModal={{this.showCancelDialog}}
							@model={{this.model}}
							@onCancel={{this.onCancel}}
							@abortTransitionRoute={{abortRoute}}
						/>
				{{/if}}
		`,
			context: {
				...args,
				loadTranslations: loadTranslations(),
				createStoreMock: createStoreMock()
			}
		};
	},

	name: "dirty-route-confirmation",

	argTypes: {
		toggleModal: {
			type: {
				name: "boolean"
			},
			control: {
				disable: true,
			},

			description: "Show the confirmation popup based on the toggle",
		},

		model: {
			type: {
				name: "object",
				required: true,
			},

			control: {
				disable: true,
			},

			description:
				"Any ember model which needs to be tracked form dirty confirmation",
		},

		onCancel: {
			type: {
				name: "function",
				required: true,
			},

			description: "Callback for on cancel",
		},

		abortTransitionRoute: {
			type: {
				name: "string",
			},

			description: "Route to be passed for check dirty confirmation",
		},
	},

	args: {
		abortRoute: "admin.post-incident-reports.manage.templates"
	}
};