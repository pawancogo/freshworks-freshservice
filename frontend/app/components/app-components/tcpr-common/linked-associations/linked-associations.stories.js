import { hbs } from "ember-cli-htmlbars";
import { getOwner } from "@ember/application";
import { on } from "@ember/object/evented";
import { setProperties } from "@ember/object";

const createStoreMock = () => {
	return on("init", async function () {
		const context = getOwner(this);
		const store = context.lookup("service:store");
		const currentUser = context.lookup("service:current-user");
    const model = store.createRecord("change", {
			id: 4,
			subject: "Test Subject",
			priorityName: "Low",
			priority: 1,
      status: 1,
			statusNameText: "Open",
			workspaceId: 30,
			humanDisplayId: "CHN-4",
			associatedProblemCount: 1,
			associatedIncidentCount: 2
		});
		setProperties(currentUser, {
			hasScopedAbilities: () => true,
		});
		this.set("model", model);
	});
};

export default {
  title: "app-components/tcpr-common/linked-associations",
	component: "AppComponents::TcprCommon::LinkedAssociations"
};

export const LinkedAssociations = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded}}
          <div id='ember-testing'>
            <AppComponents::TcprCommon::LinkedAssociations
              @showModal={{showModal}}
              @model={{this.model}}
              @toggleModal={{toggleModal}}
              @modules={{modules}}
            />
          </div>
        {{/if}}
      `,
      context: {
        ...args,
        loadTranslations: loadTranslations(),
        createStoreMock: createStoreMock(),
      },
    };
  },

  name: "linked-associations",

  argTypes: {
    showModal: {
      type: { name: 'boolean', required: true },
      description: "Show or hides the linked association side modal"
    },
    model: {
      type: { name: "object", required: true },
      description: "Change Model"
    },
    toggleModal: {
      type: { name: 'function' },
      description: "Will call the function whenever we close the side modal"
    },
    modules: {
      type: { name: 'array' },
      description: "Need to pass the modules which needs to be shown in linked associations side modal"
    }
  },

  args: {
    modules: ['ticket', 'problem'],
    showModal: true,
    toggleModal: () => {}
  }
};
