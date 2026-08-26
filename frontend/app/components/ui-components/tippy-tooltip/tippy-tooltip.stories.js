import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'ui-components/tippy-tooltip',
  component: 'UiComponentsTippyTooltip',
  parameters: {
    docs: {
      description: {
        component: 'A flexible tooltip component based on tippy.js. Can display text or custom content on hover, focus, or manual control.'
      }
    }
  }
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
        <UiComponents::TippyTooltip
          @text="{{this.text}}"
          @side="{{this.side}}"
          @delay="{{this.delay}}"
          @arrow="{{this.arrow}}"
          @hideOnClick="{{this.hideOnClick}}"
        >
          <button type="button" class="btn btn-primary">
            Hover me for tooltip
          </button>
        </UiComponents::TippyTooltip>
      `,
      context: {
        text: args.text,
        side: args.side,
        delay: args.delay,
        arrow: args.arrow,
        hideOnClick: args.hideOnClick
      }
    };
  },
  argTypes: {
    text: {
      control: 'text',
      description: 'Text content to display in the tooltip'
    },
    side: {
      control: { type: 'select' },
      options: ['top', 'bottom', 'left', 'right', 'auto'],
      description: 'Tooltip placement position'
    },
    delay: {
      control: { type: 'number', min: 0, max: 2000, step: 100 },
      description: 'Delay before showing the tooltip (in ms)'
    },
    arrow: {
      control: 'boolean',
      description: 'Whether to show an arrow on the tooltip'
    },
    hideOnClick: {
      control: 'boolean',
      description: 'Whether to hide the tooltip when clicking'
    }
  },
  args: {
    text: 'This is a helpful tooltip!',
    side: 'top',
    delay: 0,
    arrow: true,
    hideOnClick: true
  }
};

export const WithCustomContent = {
  render: () => {
    return {
      template: hbs`
        <UiComponents::TippyTooltip @side="bottom" @arrow={{true}}>
          <:target>
            <button type="button" class="btn btn-secondary">
              Custom Content Tooltip
            </button>
          </:target>
          <:tooltip>
            <div>
              <strong>Rich Content</strong>
              <p>This tooltip can contain HTML content!</p>
              <ul>
                <li>Lists</li>
                <li>Links</li>
                <li>Any HTML</li>
              </ul>
            </div>
          </:tooltip>
        </UiComponents::TippyTooltip>
      `
    };
  },
  parameters: {
    docs: {
      description: {
        story: 'Tooltip with custom HTML content using named blocks.'
      }
    }
  }
};

export const DifferentPlacements = {
  render: () => {
    return {
      template: hbs`
        <div style="display: flex; gap: 20px; justify-content: center; padding: 60px;">
          <UiComponents::TippyTooltip @text="Top tooltip" @side="top">
            <button type="button" class="btn btn-outline-primary">Top</button>
          </UiComponents::TippyTooltip>
          
          <UiComponents::TippyTooltip @text="Bottom tooltip" @side="bottom">
            <button type="button" class="btn btn-outline-primary">Bottom</button>
          </UiComponents::TippyTooltip>
          
          <UiComponents::TippyTooltip @text="Left tooltip" @side="left">
            <button type="button" class="btn btn-outline-primary">Left</button>
          </UiComponents::TippyTooltip>
          
          <UiComponents::TippyTooltip @text="Right tooltip" @side="right">
            <button type="button" class="btn btn-outline-primary">Right</button>
          </UiComponents::TippyTooltip>
        </div>
      `
    };
  },
  parameters: {
    docs: {
      description: {
        story: 'Demonstration of different tooltip placement options.'
      }
    }
  }
};

export const WithDelay = {
  render: () => {
    return {
      template: hbs`
        <div style="display: flex; gap: 20px; justify-content: center;">
          <UiComponents::TippyTooltip @text="No delay" @delay={{0}}>
            <button type="button" class="btn btn-success">No Delay</button>
          </UiComponents::TippyTooltip>
          
          <UiComponents::TippyTooltip @text="500ms delay" @delay={{500}}>
            <button type="button" class="btn btn-warning">500ms Delay</button>
          </UiComponents::TippyTooltip>
          
          <UiComponents::TippyTooltip @text="1000ms delay" @delay={{1000}}>
            <button type="button" class="btn btn-danger">1000ms Delay</button>
          </UiComponents::TippyTooltip>
        </div>
      `
    };
  },
  parameters: {
    docs: {
      description: {
        story: 'Tooltips with different delay timings before appearing.'
      }
    }
  }
};

export const WithoutArrow = {
  render: () => {
    return {
      template: hbs`
        <UiComponents::TippyTooltip 
          @text="This tooltip has no arrow" 
          @side="top" 
          @arrow={{false}}
        >
          <button type="button" class="btn btn-info">
            No Arrow Tooltip
          </button>
        </UiComponents::TippyTooltip>
      `
    };
  },
  parameters: {
    docs: {
      description: {
        story: 'Tooltip without an arrow pointer.'
      }
    }
  }
};

export const OnText = {
  render: () => {
    return {
      template: hbs`
        <p style="padding: 20px; line-height: 1.6;">
          This is some text with a 
          <UiComponents::TippyTooltip @text="This explains the important term">
            <span style="text-decoration: underline; cursor: help;">
              tooltip on a word
            </span>
          </UiComponents::TippyTooltip>
          in the middle of a sentence. You can use tooltips to provide 
          additional context without cluttering the interface.
        </p>
      `
    };
  },
  parameters: {
    docs: {
      description: {
        story: 'Tooltip attached to inline text elements for contextual help.'
      }
    }
  }
};
