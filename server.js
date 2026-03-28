const express = require('express');
const http = require('http');
const { Server } = require('socket.io');

const app = express();
const server = http.createServer(app);
const io = new Server(server);

const path = require('path');
app.use(express.static(path.join(__dirname, 'public')));

// Serve video.mp4 from project root
app.get('/video.mv', (req, res) => {
  res.sendFile(path.join(__dirname, 'video.mov'));
});

// Embarrassing default questions
const DEFAULT_QUESTIONS = [
  "Have you ever blamed a fart on someone else?",
  "What's the longest you've ever sat on a toilet doing nothing?",
  "Have you ever clogged someone else's toilet and not told them?",
  "What's the most embarrassing thing on your phone right now?",
  "Have you ever pretended to wash your hands?",
  "What's the worst lie you've told this week?",
  "Have you ever waved back at someone who wasn't waving at you?",
  "What's the pettiest reason you've stopped talking to someone?",
  "Have you ever stalked an ex's social media from a fake account?",
  "What's the most unhinged thing you've googled?",
  "Have you ever eaten food you dropped on the floor?",
  "What's something you pretend to like but actually hate?",
  "Have you ever lied about reading a book?",
  "What's the most embarrassing autocorrect you've sent?",
  "Have you ever fake-laughed so hard you forgot what was funny?",
  "What's your most pathetic guilty pleasure?",
  "Have you ever pretended to be on a phone call to avoid someone?",
  "What's the longest you've gone without showering?",
  "Have you ever said 'I love you' to the wrong person?",
  "What's the most embarrassing thing a roommate has caught you doing?",
  "Have you ever lied about your age? What was the context?",
  "What's the worst outfit you've worn thinking you looked amazing?",
  "Have you ever cried at a commercial? Which one?",
  "What's the pettiest thing you've ever done to a coworker?",
  "Have you ever eaten someone else's food from a shared fridge?",
];

let usedDefaultQuestions = [];

function getRandomDefaultQuestion() {
  // Reset pool if exhausted
  if (usedDefaultQuestions.length >= DEFAULT_QUESTIONS.length) {
    usedDefaultQuestions = [];
  }
  const available = DEFAULT_QUESTIONS.filter(q => !usedDefaultQuestions.includes(q));
  const q = available[Math.floor(Math.random() * available.length)];
  usedDefaultQuestions.push(q);
  return { text: q, from: 'THE TOILET' };
}

// State
let state = {
  occupied: false,
  faceDetectedAt: null,
  protocolActive: false,
  questionsAnswered: 0,
  requiredAnswers: 3,
  currentQuestion: null,
  currentTranscript: '',
  questionQueue: [],
  waitingCount: 0,
  sessionLog: [],      // current session Q&As
  allSessions: [],     // all past sessions
  sessionStartTime: null,
  flushUnlocked: false,
  occupantName: null,
};

function resetSession() {
  if (state.sessionLog.length > 0) {
    state.allSessions.push({
      timestamp: state.sessionStartTime,
      duration: Date.now() - state.sessionStartTime,
      qas: [...state.sessionLog],
      totalQuestions: state.questionsAnswered,
      occupantName: state.occupantName || 'Anonymous',
    });
  }
  state.occupied = false;
  state.faceDetectedAt = null;
  state.protocolActive = false;
  state.questionsAnswered = 0;
  state.currentQuestion = null;
  state.currentTranscript = '';
  state.questionQueue = [];
  state.sessionLog = [];
  state.sessionStartTime = null;
  state.flushUnlocked = false;
  state.occupantName = null;
  io.emit('state-update', getPublicState());
  io.emit('sessions-update', state.allSessions);
}

function getPublicState() {
  return {
    occupied: state.occupied,
    protocolActive: state.protocolActive,
    questionsAnswered: state.questionsAnswered,
    requiredAnswers: state.requiredAnswers,
    currentQuestion: state.currentQuestion,
    currentTranscript: state.currentTranscript,
    questionQueue: state.questionQueue.map(q => q.text),
    queueLength: state.questionQueue.length,
    waitingCount: state.waitingCount,
    sessionLog: state.sessionLog,
    sessionStartTime: state.sessionStartTime,
    flushUnlocked: state.flushUnlocked,
    occupantName: state.occupantName,
    elapsed: state.sessionStartTime ? Date.now() - state.sessionStartTime : 0,
  };
}

function serveNextQuestion() {
  if (state.questionQueue.length > 0) {
    state.currentQuestion = state.questionQueue.shift();
  } else if (state.protocolActive && !state.flushUnlocked) {
    // No crowd questions — pull an embarrassing default
    state.currentQuestion = getRandomDefaultQuestion();
  } else {
    state.currentQuestion = null;
  }
  state.currentTranscript = '';
  io.emit('state-update', getPublicState());
  if (state.currentQuestion) {
    io.emit('new-question', state.currentQuestion);
  }
}

io.on('connection', (socket) => {
  // Send current state on connect
  socket.emit('state-update', getPublicState());
  socket.emit('sessions-update', state.allSessions);

  // Face detected inside bathroom
  socket.on('face-detected', () => {
    if (!state.occupied) {
      state.occupied = true;
      state.sessionStartTime = Date.now();
      io.emit('state-update', getPublicState());
    }
  });

  // Set occupant name
  socket.on('set-name', (data) => {
    state.occupantName = data.name || 'Anonymous';
    io.emit('state-update', getPublicState());
  });

  // 30 seconds elapsed, activate protocol
  socket.on('activate-protocol', () => {
    if (state.occupied && !state.protocolActive) {
      state.protocolActive = true;
      serveNextQuestion();
      io.emit('state-update', getPublicState());
      io.emit('protocol-activated', {});
    }
  });

  // Face lost
  socket.on('face-lost', () => {
    // Don't immediately reset — they might just be looking away
  });

  // Outside person submits a question
  socket.on('submit-question', (data) => {
    const q = { text: data.text, from: data.from || 'Anonymous' };
    state.questionQueue.push(q);
    io.emit('state-update', getPublicState());
    // If no current question, serve this one
    if (state.protocolActive && !state.currentQuestion) {
      serveNextQuestion();
    }
  });

  // Live transcript update from inside
  socket.on('transcript-update', (data) => {
    state.currentTranscript = data.text;
    io.emit('transcript-update', { text: data.text });
  });

  // Answer finalized from inside
  socket.on('answer-submitted', (data) => {
    if (state.currentQuestion) {
      state.sessionLog.push({
        question: state.currentQuestion.text,
        from: state.currentQuestion.from,
        answer: data.text,
        timestamp: Date.now(),
      });
      state.questionsAnswered++;

      if (state.questionsAnswered >= state.requiredAnswers) {
        state.flushUnlocked = true;
      }

      io.emit('answer-finalized', {
        question: state.currentQuestion.text,
        answer: data.text,
      });

      io.emit('state-update', getPublicState());
      serveNextQuestion();
    }
  });

  // Skip (no more speech detected, move on)
  socket.on('skip-question', () => {
    if (state.currentQuestion) {
      state.sessionLog.push({
        question: state.currentQuestion.text,
        from: state.currentQuestion.from,
        answer: '[REFUSED TO ANSWER]',
        timestamp: Date.now(),
      });
      // Skipping doesn't count toward progress
      io.emit('state-update', getPublicState());
      serveNextQuestion();
    }
  });

  // Waiting count
  socket.on('join-wait', () => {
    state.waitingCount++;
    // Increase pressure
    if (state.waitingCount >= 5) {
      state.requiredAnswers = Math.max(state.requiredAnswers, 5);
    }
    io.emit('state-update', getPublicState());
  });

  socket.on('leave-wait', () => {
    state.waitingCount = Math.max(0, state.waitingCount - 1);
    io.emit('state-update', getPublicState());
  });

  // Safe exit — session complete
  socket.on('safe-exit', () => {
    resetSession();
  });

  // Emergency reset
  socket.on('reset', () => {
    resetSession();
  });
});

const PORT = process.env.PORT || 3000;
server.listen(PORT, '0.0.0.0', () => {
  console.log(`\n🚽 POOPTIME ENTERTAINMENT PROTOCOL`);
  console.log(`   Server running on port ${PORT}`);
  console.log(`\n   Inside tablet:  http://localhost:${PORT}/inside.html`);
  console.log(`   Outside screen: http://localhost:${PORT}/outside.html`);
  console.log(`   Public log:     http://localhost:${PORT}/log.html`);
  console.log(`\n   On your network, replace localhost with your IP address.`);
  console.log(`   Find it with: hostname -I (linux) or ipconfig (windows)\n`);
});
