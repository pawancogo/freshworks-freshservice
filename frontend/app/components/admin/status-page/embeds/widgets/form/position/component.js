import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { WIDGET_STYLES } from 'freshservice/constants/admin/status-page/embeds/widgets';

/**
 * This component is used to render position field widget embed
 */
export default class AdminStatusPageEmbedsWidgetFormPositionComponent extends Component {
	widgetStyles = WIDGET_STYLES;

	@reads('args.schema.fieldOptions.config') positionFieldSchema;
}
