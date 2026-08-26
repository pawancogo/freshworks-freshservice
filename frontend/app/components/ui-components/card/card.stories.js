import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'ui-components/card',
	component: 'UiComponentsCard',
};

export const Default = {
	render: () => {
		return {
			template: hbs`
			<div style='background-color:#F5F7F9; padding: 20px;'>
				<UiComponents::Card @class='my-card' as |card|>
					<card.title> Card Title </card.title>
					<card.content>
						<div class='mr5'>
							<h2 style='font-weight:600'>Sub heading</h2>
							<p>Lorem Ipsum is simply dummy text of the printing and typesetting industry. Lorem Ipsum has been the industry's standard dummy text ever since the 1500s, when an unknown printer took a galley of type and scrambled it to make a type specimen book. It has survived not only five centuries, but also the leap into electronic typesetting, remaining essentially unchanged. It was popularised in the 1960s with the release of Letraset sheets containing Lorem Ipsum passages, and more recently with desktop publishing software like Aldus PageMaker including versions of Lorem Ipsum</p>
						</div>
							<div>
							<h2 style='font-weight:600'>Sub heading</h2>
							<p>Lorem Ipsum is simply dummy text of the printing and typesetting industry. Lorem Ipsum has been the industry's standard dummy text ever since the 1500s, when an unknown printer took a galley of type and scrambled it to make a type specimen book. It has survived not only five centuries, but also the leap into electronic typesetting, remaining essentially unchanged. It was popularised in the 1960s with the release of Letraset sheets containing Lorem Ipsum passages, and more recently with desktop publishing software like Aldus PageMaker including versions of Lorem Ipsum</p>
						</div>
					</card.content>
				</UiComponents::Card>
			</div>
`,
		};
	},

	name: 'Default',
};
