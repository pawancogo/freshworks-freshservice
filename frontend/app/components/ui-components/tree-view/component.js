import Component from '@glimmer/component';
import { reads } from 'macro-decorators';

export default class TreeViewComponent extends Component {
    
    // args
    recordIdPath = this.args.recordIdPath;
    parentIdPath = this.args.parentIdPath;
    labelPath = this.args.labelPath;
    
    @reads('args.selectedNodeId') selectedNodeId;
    @reads('args.data') flatData;


    getNode(rec) {
        return {
            id: rec[this.recordIdPath],
            label: rec[this.labelPath],
            children: [],
            hasChildren: false,
            expanded: false
        }
    }

    get treeData() {
        if(this.args.treeData) return this.args.treeData;

        let tree = {};
        const hierarchyMap = new Map();
        
        if(!this.flatData) return {};

        this.flatData.forEach(rec => {
            const recordId = rec[this.recordIdPath];
            hierarchyMap.set(recordId, this.getNode(rec));
        });
    
        this.flatData.forEach(rec => {
            const recordId = rec[this.recordIdPath], parentId = rec[this.parentIdPath];
            const node = hierarchyMap.get(recordId);

            if (this.selectedNodeId && +node.id === this.selectedNodeId) node.isSelected = true;
            
            if (parentId === null) {
                tree[recordId] = node;
            } else {
                const parentNode = hierarchyMap.get(parentId);
                parentNode.children.push(node);
                parentNode.hasChildren = parentNode.children.length > 0;
            }
        });

        tree = Object.values(tree);
    
        return this.args.displayRootNode ? tree : tree[0].children;
    }
}
