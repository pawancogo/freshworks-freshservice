// TODO: Need to move this file as class based context.
// Note:: This file is used only for dashboard gridstack position allocation.

import { isEqual } from '@ember/utils';
import { set, get } from '@ember/object';

const loadWidget = (model, currentWidget) => {
	let widgetArray = model.toArray();
	widgetArray.push(currentWidget);

	return calcWidgetPosition(widgetArray, currentWidget);
}

const calcWidgetPosition = (widgetArray, widget) => {
	if (!canFit(widgetArray, widget)) {
		widget = incrementWidget(widget);
		widget = calcWidgetPosition(widgetArray, widget);
	}

	return widget;
}

const canFit = (widgetArray, widget) => {
	let canFit = true;

	for (let i = 0; i < widgetArray.length; i++) {
		let w2 = widgetArray[i];

		if (!isEqual(get(w2, '_uniq'), get(widget, '_uniq'))) {
			canFit = !isCollide(widget, w2);

			if (!canFit) {
				break;
			}
		}
	}

	return canFit;
}

const incrementWidget = (widget) => {
	widget.incrementProperty('x');
	let maxCol = 6;
	if (maxCol < (get(widget, 'x') + get(widget, 'width'))) {
		set(widget, 'x', 0);
		widget.incrementProperty('y');
	}

	return widget;
}

const isCollide = (rect1, rect2) => {
	return (get(rect1, 'x') < get(rect2, 'x') + get(rect2, 'width')
	&& get(rect1, 'x') + get(rect1, 'width') > get(rect2, 'x')
	&& get(rect1, 'y') < get(rect2, 'y') + get(rect2, 'height')
	&& get(rect1, 'height') + get(rect1, 'y') > get(rect2, 'y'));
}

export default loadWidget;
