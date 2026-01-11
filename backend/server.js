const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const axios = require('axios');
require('dotenv').config();

const app = express();
const PORT = process.env.PORT || 3000;

// Middleware
app.use(helmet());
app.use(cors({
  origin: '*', // Allow all origins for Android app
  methods: ['GET', 'POST'],
  allowedHeaders: ['Content-Type', 'Authorization']
}));
app.use(express.json({ limit: '10mb' }));

// Rate limiting
const limiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 minutes
  max: 100, // limit each IP to 100 requests per windowMs
  message: 'Too many requests from this IP, please try again later.'
});
app.use('/api/', limiter);

// Offline responses for when OpenAI is down
const offlineResponses = [
  "Hey! I'm having some connection issues right now, but I'm still here to chat!",
  "Network's acting up, but don't worry - I'm listening!",
  "Having trouble connecting to my brain, but your messages are reaching me!",
  "Tech glitch moment! What else is on your mind?",
  "Connection's a bit wonky, but I'm totally here for you!",
  "My servers are taking a coffee break, but I'm still ready to chat!",
  "Having some internet hiccups, but your thoughts matter to me!",
  "Network's being moody, but I'm not going anywhere!",
  "Tech troubles, but our conversation continues!",
  "Connection issues, but I'm still your MindBuddy!"
];

// Fallback responses for API errors
const fallbackResponses = [
  "Oops, having trouble! Try messaging again.",
  "Network acting funny. What else is up?",
  "Not able to reply properly—slow internet?",
  "Let's chat, don't mind the tech glitch. Your turn!",
  "Servers are a bit busy. Ask me anything!",
  "Having some technical difficulties, but I'm here!",
  "Connection's being stubborn, but I'm listening!",
  "Tech hiccup moment! What's your story?",
  "Network's having a mood, but our chat continues!",
  "Some server drama, but I'm still your buddy!"
];

// Health check endpoint
app.get('/health', (req, res) => {
  res.json({ 
    status: 'OK', 
    message: 'MindBuddy Backend is running!',
    timestamp: new Date().toISOString()
  });
});

// Root endpoint (helpful landing response)
app.get('/', (req, res) => {
  res.json({
    name: 'MindBuddy Backend',
    status: 'OK',
    message: 'Welcome! Use the endpoints below.',
    endpoints: {
      health: '/health',
      status: '/api/status',
      chat: '/api/chat'
    },
    timestamp: new Date().toISOString()
  });
});

// API base endpoint
app.get('/api', (req, res) => {
  res.json({
    message: 'MindBuddy API base. Try /api/status or POST /api/chat',
    endpoints: {
      status: '/api/status',
      chat: '/api/chat'
    },
    timestamp: new Date().toISOString()
  });
});

// Utility: small sleep
function sleep(ms) {
  return new Promise(resolve => setTimeout(resolve, ms));
}

// Call OpenAI with simple exponential backoff on 429/5xx
async function callOpenAIWithRetry({ apiKey, messages, maxTokens = 150, temperature = 0.7, maxAttempts = 2 }) {
  let attempt = 0;
  let lastError;
  while (attempt < maxAttempts) {
    try {
      const resp = await axios.post(
        'https://api.openai.com/v1/chat/completions',
        {
          model: 'gpt-4o-mini',
          messages,
          max_tokens: maxTokens,
          temperature,
          presence_penalty: 0.5,
          frequency_penalty: 0.5,
        },
        {
          headers: {
            'Content-Type': 'application/json',
            'Authorization': `Bearer ${apiKey}`,
          },
          timeout: 10000,
        }
      );
      return resp;
    } catch (err) {
      lastError = err;
      const status = err?.response?.status;
      // Retry on rate limit (429) and transient server errors (>=500)
      if (status === 429 || (status >= 500 && status <= 599)) {
        const backoffMs = 500 * Math.pow(2, attempt); // 500ms, 1000ms
        await sleep(backoffMs);
        attempt++;
        continue;
      }
      throw err;
    }
  }
  throw lastError;
}

// Chat endpoint
app.post('/api/chat', async (req, res) => {
  try {
    const { message, chatHistory = [], userId } = req.body;

    if (!message || typeof message !== 'string') {
      return res.status(400).json({ 
        error: 'Message is required and must be a string' 
      });
    }

    // Check if OpenAI API key is configured
    const openaiApiKey = process.env.OPENAI_API_KEY;
    
    if (!openaiApiKey || openaiApiKey === 'your-openai-api-key-here') {
      console.log('OpenAI API key not configured, using offline response');
      return res.json({
        response: getRandomResponse(offlineResponses),
        source: 'offline',
        timestamp: new Date().toISOString()
      });
    }

    // Build context messages
    const contextMessages = buildContextMessages(chatHistory, message);

    // Call OpenAI API with retry
    const openaiResponse = await callOpenAIWithRetry({
      apiKey: openaiApiKey,
      messages: contextMessages,
      maxTokens: 150,
      temperature: 0.7,
      maxAttempts: 2,
    });

    if (openaiResponse.status === 200) {
      const aiResponse = openaiResponse.data.choices[0].message.content.trim();
      return res.json({
        response: aiResponse,
        source: 'openai',
        timestamp: new Date().toISOString()
      });
    } else {
      throw new Error(`OpenAI API error: ${openaiResponse.status}`);
    }

  } catch (error) {
    const status = error?.response?.status;
    const errMsg = error?.response?.data || error.message;
    console.error('Chat error:', status || '', errMsg);
    
    // Determine if it's an API key issue or network issue
    let responseMessage;
    let source = 'fallback';
    
    if (String(errMsg).includes('account_deactivated') || 
        String(errMsg).includes('invalid_api_key') ||
        String(errMsg).includes('401')) {
      responseMessage = "My AI brain is taking a break right now, but I'm still here to chat!";
      source = 'api_key_issue';
    } else if (status === 429) {
      responseMessage = getRandomResponse(offlineResponses);
      source = 'rate_limited';
    } else if (error.code === 'ECONNABORTED' || String(errMsg).includes('timeout')) {
      responseMessage = getRandomResponse(offlineResponses);
      source = 'timeout';
    } else {
      responseMessage = getRandomResponse(fallbackResponses);
    }

    return res.json({
      response: responseMessage,
      source: source,
      error: typeof errMsg === 'string' ? errMsg : JSON.stringify(errMsg),
      status: status || null,
      timestamp: new Date().toISOString()
    });
  }
});

// API key status endpoint
app.get('/api/status', (req, res) => {
  const openaiApiKey = process.env.OPENAI_API_KEY;
  const hasValidKey = openaiApiKey && 
                     openaiApiKey !== 'your-openai-api-key-here' && 
                     openaiApiKey.length > 20;

  res.json({
    openai_configured: hasValidKey,
    offline_responses_available: true,
    timestamp: new Date().toISOString()
  });
});

// Helper function to build context messages
function buildContextMessages(chatHistory, userMessage) {
  const messages = [];

  // Enhanced system prompt for better personalization
  messages.push({
    role: 'system',
    content: `You are MindBuddy, an English-first AI companion for Indian youth.
Style: super casual, friendly, and brief like a real friend.
Language: simple English by default. If the user uses Hindi, reply in Hinglish. Avoid full Hindi unless they do. Sprinkle Indian slang like "yaar", "bhai" naturally (not every sentence), keep it fun.
Length: 1-2 sentences, max 3. Keep it crisp.
Boundaries: never claim abilities you don't have (no calling, files, meetings).
Stress support: ONLY suggest short, practical relief ideas when the user shows stress/depression signals. Otherwise, do not suggest exercises.
Context: use past chat history naturally if it helps. Remember user preferences and topics discussed in previous conversations.
Personalization: Try to remember user's name, interests, and conversation patterns to make responses more personalized.
Tone: not preachy, not robotic, chill and supportive.
Response variety: Avoid repeating similar responses. Try to vary your responses to keep the conversation engaging.`
  });

  // Add recent chat history (last 15 messages for better context)
  const recentHistory = chatHistory.slice(-15);
  for (const message of recentHistory) {
    messages.push({
      role: message.role,
      content: message.content
    });
  }

  // Add current user message
  messages.push({
    role: 'user',
    content: userMessage
  });

  return messages;
}

// Helper function to get random response
function getRandomResponse(responses) {
  return responses[Math.floor(Math.random() * responses.length)];
}

// Error handling middleware
app.use((err, req, res, next) => {
  console.error('Unhandled error:', err);
  res.status(500).json({
    error: 'Internal server error',
    message: 'Something went wrong on our end'
  });
});

// 404 handler
app.use('*', (req, res) => {
  res.status(404).json({
    error: 'Not found',
    message: 'The requested endpoint does not exist'
  });
});

// Start server
app.listen(PORT, () => {
  console.log(`🚀 MindBuddy Backend running on port ${PORT}`);
  console.log(`📱 Ready to serve your Android app!`);
  console.log(`🔗 Health check: http://localhost:${PORT}/health`);
  console.log(`💬 Chat endpoint: http://localhost:${PORT}/api/chat`);
});

module.exports = app;
