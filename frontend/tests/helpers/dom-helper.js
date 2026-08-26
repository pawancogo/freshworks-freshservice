const getCssVariable = (style, variable) => {
	const element = document.createElement('div');
  element.style.cssText = style;
  return element.style.getPropertyValue(variable) || '';
};

export { getCssVariable };
