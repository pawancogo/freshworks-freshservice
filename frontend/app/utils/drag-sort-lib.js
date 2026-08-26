export default {
	POSITION_KEY: 'position',

	updateReorderPositions: async function(
		listData,
		{ url = '', fetch = null, updatePositionsInList = false}) {

		const { sourceList, sourceIndex, targetList, targetIndex, reorderPosition = null } = listData;
		if (sourceList === targetList && sourceIndex === targetIndex) {
			return;
		}

		const startPosition = Math.min(sourceIndex, targetIndex),
			endPosition = Math.max(sourceIndex, targetIndex);

		this.getReorderedListAfterDrag(sourceList, sourceIndex, targetIndex, targetList);
		if(reorderPosition) {
			this.getUpdatedPositionsAndChangedKeys(sourceList, startPosition, endPosition, reorderPosition);
		}

		if(fetch && url && reorderPosition) {
			this.saveReorderPositions(url,fetch,reorderPosition, sourceList, startPosition, endPosition, updatePositionsInList);
		}
	},

	
	/**
	 * 
	 * @param {String} url - rorder url
	 * @param {Object} fetch - Service for fetch request
	 * @param {Object} reorderlist - Object with list of changed indexes
	 */
	
	saveReorderPositions: async function(url ,fetch, reorderPosition, sourceList, startPosition, endPosition, updatePositionsInList) {
		await fetch.request(url, {
			method: 'PUT',
			body: reorderPosition
		}).then(() => {
			if(updatePositionsInList) {
				for(let itemIndex = startPosition; itemIndex <= endPosition; itemIndex++) {
					const listItem = sourceList.objectAt(itemIndex);
					listItem[this.POSITION_KEY] = itemIndex + 1;
				}
			}
		}).catch((error) => {
			console.error('Error updating positions', error);
		});
	},

	/**
	 * @param {Array} list - List of objects to reorder index
	 * @returns List with udpated index
	 */
	getReorderedListAfterDrag: function(sourceList, sourceIndex, targetIndex, targetList) {
		const movedItem = sourceList.objectAt(sourceIndex);
		sourceList.removeAt(sourceIndex);
		targetList.insertAt(targetIndex, movedItem);
	},

	/**
	 * Loop from top most index to bottom most index and update positions
	 * @param {Array} list - List of objects to edit position key in each one
	 * @param {Number} sourceIndex
	 * @param {Number} targetIndex
	 * @returns List with positions udpated
	 */
	getUpdatedPositionsAndChangedKeys: function(sourceList, sourceIndex, targetIndex, reorderPosition) {
		let startPosition = Math.min(sourceIndex, targetIndex),
		endPosition = Math.max(sourceIndex, targetIndex);

		for(let itemIndex = startPosition; itemIndex <= endPosition; itemIndex++) {
			const listItem = sourceList.objectAt(itemIndex);
			reorderPosition['reorderlist'][listItem.id] = itemIndex + 1;
		}
	},

	updateElementPosition: function(event, element, classProperty) {
		let target = element.querySelector(classProperty);
		let { x, y } = element.getBoundingClientRect();

		if (typeof event.dataTransfer !== 'undefined' && event.dataTransfer.setDragImage) {
			event.dataTransfer.setDragImage(target, event.clientX - x, event.clientY - y);
		}
	}
}
