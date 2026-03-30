interface Message {
  role: 'user' | 'assistant';
  content: string;
}

interface AnthropicRequest {
  model: string;
  max_tokens: number;
  messages: Message[];
  system?: string;
}

interface AnthropicResponse {
  content: Array<{ type: string; text: string }>;
  usage?: {
    input_tokens: number;
    output_tokens: number;
  };
}

interface LLMResponse {
  content: string;
  usage?: {
    input_tokens: number;
    output_tokens: number;
  };
}

export type LLMProvider = 'anthropic' | 'local';

export interface LLMConfig {
  provider: LLMProvider;
  anthropicApiKey?: string;
  localUrl?: string;
  localModel?: string;
}

export class LLMClient {
  private config: LLMConfig;
  private model: string = 'claude-sonnet-4-20250514';

  constructor(config: string | LLMConfig) {
    if (typeof config === 'string') {
      // Legacy mode: assume Anthropic
      this.config = {
        provider: 'anthropic',
        anthropicApiKey: config,
      };
    } else {
      this.config = config;
    }
    this.validateConfig();
  }

  private validateConfig(): void {
    if (this.config.provider === 'anthropic') {
      if (!this.config.anthropicApiKey) {
        throw new Error(
          'ANTHROPIC_API_KEY required when using anthropic provider'
        );
      }
    }
    
    if (this.config.provider === 'local') {
      if (!this.config.localUrl) {
        throw new Error('LOCAL_LLM_URL required for local provider');
      }
    }
    
    if (!['anthropic', 'local'].includes(this.config.provider)) {
      throw new Error(
        `Invalid provider: ${this.config.provider}. Must be 'anthropic' or 'local'`
      );
    }
  }

  private async sendMessageAnthropic(
    userMessage: string,
    systemPrompt?: string
  ): Promise<LLMResponse> {
    const messages: Message[] = [{ role: 'user', content: userMessage }];

    const requestBody: AnthropicRequest = {
      model: this.model,
      max_tokens: 4096,
      messages,
    };

    if (systemPrompt) {
      requestBody.system = systemPrompt;
    }

    const response = await fetch('https://api.anthropic.com/v1/messages', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-api-key': this.config.anthropicApiKey!,
        'anthropic-version': '2023-06-01',
      },
      body: JSON.stringify(requestBody),
    });

    if (!response.ok) {
      const errorText = await response.text();
      throw new Error(`LLM API error: ${response.status} - ${errorText}`);
    }

    const data = await response.json() as AnthropicResponse;

    if (!data.content || data.content.length === 0) {
      throw new Error('LLM API returned empty content array');
    }

    return {
      content: data.content[0].text,
      usage: data.usage,
    };
  }

  private async sendMessageLocal(
    userMessage: string,
    systemPrompt?: string
  ): Promise<LLMResponse> {
    const messages: any[] = [];
    
    if (systemPrompt) {
      messages.push({ role: 'system', content: systemPrompt });
    }
    messages.push({ role: 'user', content: userMessage });

    const url = `${this.config.localUrl}/v1/chat/completions`;
    
    try {
      const response = await fetch(url, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer dummy-key',
        },
        body: JSON.stringify({
          messages,
          temperature: 0.7,
          max_tokens: 4096,
        }),
      });

      if (!response.ok) {
        const errorText = await response.text();
        throw new Error(
          `Local LLM error (${response.status}): ${errorText}\n` +
          `URL: ${url}\n` +
          `Check that LM Studio server is running.`
        );
      }

      const data = await response.json() as any;
      const content = data.choices?.[0]?.message?.content;
      
      if (!content) {
        throw new Error(
          'Local LLM returned invalid response format. ' +
          'Expected: choices[0].message.content'
        );
      }
      
      return {
        content,
        usage: data.usage || {
          input_tokens: 0,
          output_tokens: 0,
        },
      };
    } catch (error) {
      if (error instanceof Error && error.message.includes('fetch failed')) {
        throw new Error(
          `Local LLM error: Connection failed\n` +
          `URL: ${url}\n` +
          `Check that LM Studio server is running on ${this.config.localUrl}`
        );
      }
      throw error;
    }
  }

  async sendMessage(
    userMessage: string,
    systemPrompt?: string
  ): Promise<LLMResponse> {
    if (this.config.provider === 'anthropic') {
      return this.sendMessageAnthropic(userMessage, systemPrompt);
    } else {
      return this.sendMessageLocal(userMessage, systemPrompt);
    }
  }

  async generateJSON<T>(prompt: string, systemPrompt?: string): Promise<T> {
    // For local LLMs, enhance the system prompt to ensure JSON-only output
    let enhancedSystemPrompt = systemPrompt;
    if (this.config.provider === 'local') {
      enhancedSystemPrompt = `${systemPrompt || ''}\n\nIMPORTANT: Respond with ONLY valid JSON. Do not include any explanations, thoughts, or markdown formatting. Start your response directly with { or [.`.trim();
    }
    
    const response = await this.sendMessage(prompt, enhancedSystemPrompt);
    let content = response.content;
    
    // Try multiple extraction strategies for local LLMs
    // Strategy 1: Extract from markdown code block
    const markdownMatch = content.match(/```(?:json)?\s*\n?([\s\S]*?)\n?```/);
    if (markdownMatch) {
      content = markdownMatch[1];
    }
    
    // Strategy 2: Remove common local LLM artifacts (<think> tags, etc.)
    content = content
      .replace(/<think>[\s\S]*?<\/think>/gi, '')  // Remove <think> blocks
      .replace(/^[^{\[]*/, '')  // Remove everything before first { or [
      .replace(/[^}\]]*$/, '')  // Remove everything after last } or ]
      .trim();

    try {
      return JSON.parse(content);
    } catch (error) {
      const preview = content.substring(0, 200);
      throw new Error(
        `Failed to parse JSON response. First 200 chars: ${preview}...\nOriginal error: ${error instanceof Error ? error.message : String(error)}`
      );
    }
  }
}
