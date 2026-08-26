import { hbs } from "ember-cli-htmlbars";

export default {
	title: "app-components/tcpr-common/summary/requester-feedback/component.js",
	component: "AppComponentsTcprCommonSummaryRequesterFeedbackComponent",
};

export const Default = {
	render: (args) => {
		return {
			template: hbs`
				<AppComponents::TcprCommon::Summary::RequesterFeedback
					@surveyResult={{this.surveyResult}}
					@convoId={{this.convoId}}
				/> `,
			context: {
				...args,
			},
		};
	},

	name: "Default",

	argTypes: {
		surveyResult: {
			description: "Survey result object to be show in the UI",
			type: {
				name: "object",
			},
		},

		convoId: {
			description: "id of the element, focus should go after survey response modal closed",

			type: {
				name: "number",
			},
		},
	},

	args: {
		surveyResult: {
			id: 1, 
			score: {
				acquired_score: 5,
				total_score: 10
			}
		},
		convoId: 12,
	},
};
