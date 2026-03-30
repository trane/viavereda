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

export class LLMClient {
  private apiKey: string;
  private model: string = 'claude-sonnet-4-20250514';

  constructor(apiKey: string) {
    this.apiKey = apiKey;
  }

  async sendMessage(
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
        'x-api-key': this.apiKey,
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

  async generateJSON<T>(prompt: string, systemPrompt?: string): Promise<T> {
    const response = await this.sendMessage(prompt, systemPrompt);
    const jsonMatch = response.content.match(/```json\n([\s\S]*?)\n```/);
    const jsonText = jsonMatch ? jsonMatch[1] : response.content;

    try {
      return JSON.parse(jsonText.trim());
    } catch (error) {
      const preview = jsonText.substring(0, 200);
      throw new Error(
        `Failed to parse JSON response. First 200 chars: ${preview}...\nOriginal error: ${error instanceof Error ? error.message : String(error)}`
      );
    }
  }
}
