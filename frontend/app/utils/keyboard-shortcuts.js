const canKeyBubbleUp =
	({ "classNames": commonBlockListed = [], "elemQuery": elemQueryCommon = [] } = {}) =>
		(e, { "classNames": blockListed = [], "elemQuery": elemQueryNode = [] } = {}) => {
			let el = e?.target;
			let canBubbleUp = false;

			if (!el) return canBubbleUp;

			const blockListedArr = commonBlockListed.concat(blockListed);

			const blockListedValue = blockListedArr.some(val => el.classList?.contains(val));
			const elemQueryStr = [...elemQueryCommon, ...elemQueryNode, '[data-prevent-keydown-bubble="true"]'].join(", ");
			const isElemPrevented = el?.closest && el.closest(elemQueryStr);

			if (
				!blockListedValue && !isElemPrevented &&
				(!['INPUT', 'TEXTAREA'].includes(el.nodeName) || el.classList?.contains('ember-checkbox'))
			) {
				canBubbleUp = true;
			}

			return canBubbleUp;
		};

export {
  canKeyBubbleUp
}