import { hbs } from "ember-cli-htmlbars";

export default {
	title: "ui-components/scroll-to-view",
	component: "UiComponents::ScrollToView",
};

export const ScrollToView = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				{{#if this.translationsLoaded}}
					<div id="element-to-scroll">
							<div>Start Content</div>
							<div style="margin-top:3000px">End Content</div>
							<UiComponents::ScrollToView
							@selector{{selector}}
							/>
					</div>
				{{/if}}`,

			context: {
				...args,
				loadTranslations: loadTranslations()
			}
		};
	},

	name: "scroll-to-view",

	argTypes: {
		selector: {
			type: {
				name: "string"
			},
			control: {
				disable: true
			},
			description: "Selector to get the element to inject scroll-to-view component. If not given will take HTML as scrollable element",
		}
	},

	args: {
		selector: '#element-to-scroll'
	}
};
