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
  title: "app-components/tcpr-common/linked-associations/problems",
	component: "AppComponents::TcprCommon::LinkedAssociations::Problems"
};

export const LinkedAssociationsProblems = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded}}
          <AppComponents::TcprCommon::LinkedAssociations::Problems
            @model={{this.model}}
            @onClose={{onClose}}
          />
        {{/if}}
      `,
      context: {
        ...args,
        loadTranslations: loadTranslations(),
        createStoreMock: createStoreMock(),
      },
    };
  },

  name: "linked-associations-problems",

  argTypes: {
    model: {
      type: { name: "object", required: true },
      description: "Change Model"
    },
    onClose: {
      type: { name: 'function' },
      description: "Will call the function whenever we close the side modal"
    }
  },

  args: {
    onClose: () => {}
  }
};
