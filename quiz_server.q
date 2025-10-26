/
Quiz server

How to use:
1. Host loads this script in a q session and shares the window in a Teams call / meeting room screen
   e.g. q quiz_server.q -p 9715
2. Host connects from their own private q session with the secret password
   e.g. h:hopen `::9715:Alice:password
3. Contestants connect from their own private q sessions
   e.g. h:hopen `::9715:Bob
4. Host calls the askQuestion function from their private session
   (to make things easier, the host can define questions beforehand using quiz_template.q)
   e.g. q1:`text`answerTypes`expAnswer`checkFunction!("Do you like quizzes?";-1h;1b;{y});
        h (`askQuestion; q1)
5. Contestants call the answer function
   e.g. h (`answer;1b)
6. Host calls the showAnswer function in the server process or from their own process
   e.g. showAnswer[] or h (`showAnswer;`)
7. At any time, host can call the leaderboard function in the server process or from their own process
   e.g. leaderboard[] or h (`leaderboard;`)
\

\c 100 1000

// Get port or set it to a default value
if[0i=.quiz.port:system "p";
    system "p ", string .quiz.port:9715i];

.quiz.questionNumber:0;  // Question number counter
.quiz.blockAnswers:1b;   // Stops contestants from answering after answer is revealed

// Could have more than one host 
.quiz.hosts:([name:`$()] handle:`int$());

// Host waits for this table to fill up before starting the quiz
.quiz.contestants:([name:`$()] handle:`int$());

// Host and contestants join with hopen
.z.pw:{[name;password]
    // Names must have at least 3 characters
    if[2>count string name;
        :0b];
    // Quiz host connects with a secret password and has no .z.pg/.z.ps restrictions
    if["06405446f73ec9a2d6dc70f1289a18ba" ~ raze string md5 password;
        if[name in key .quiz.hosts;
            :0b];
        `.quiz.hosts upsert `name`handle!(name;.z.w);
        -1 "Host ", string[name], " connected!";
        :1b];
    // Contestants can use any name but it has to be unique
    if[name in key .quiz.contestants;
        :0b];
    `.quiz.contestants upsert `name`handle!(name;.z.w);
    -1 "Contestant ", string[name], " connected!";
    1b
    };

// Remove row after disconnection in case user wants to reconnect with same name
.z.pc:{[h]
    if[h in .quiz.hosts;
        -1 "Host ", string[(.quiz.hosts?h)`name], " disconnected!";
        delete from `.quiz.hosts where handle=h];
    if[h in .quiz.contestants;
        -1 "Contestant ", string[(.quiz.contestants?h)`name], " disconnected!";
        delete from `.quiz.contestants where handle=h];
    };

// Host fills this up incrementally
// Define a row with generic nulls for columns with mixed types
.quiz.questions:([questionNumber:1#0N] text:enlist""; answerTypes:enlist`short$(); expAnswer:1#(::); checkFunction:1#(::));

/
Host calls this to ask a question
args:
  text: Question string to display on the server and each contestant's console
  answerTypes: Atom or list of allowable data types for contestant answers
  expAnswer: Correct/model answer displayed by showAnswer and passed to checkFunction (can be any data type)
  checkFunction: Lambda that takes two arguments:
      expAnswer
      answers: list of answers given by contestants
    and should return a list of booleans of the same length as answers, representing correct/incorrect
\
askQuestion:{[args]
    if[not .quiz.blockAnswers;
        neg[.z.w](-1;"Still on previous question! Please call showAnswer first");
        :()];
    requiredArgs:`text`answerTypes`expAnswer`checkFunction;
    if[count missingArgs:requiredArgs except key args;
        neg[.z.w](-1;"Please provide these arguments! ",.Q.s1 missingArgs);
        :()];
    args:requiredArgs#args;
    args[`questionNumber]:.quiz.questionNumber+1;
    args[`answerTypes]:`short$ (),args[`answerTypes];
    `.quiz.questions upsert args;
    .quiz.questionNumber:args[`questionNumber];
    -1 text:"\n\nQuestion ",string[.quiz.questionNumber],": \n\n",args[`text],"\n\n";
    exec neg[handle] @\: (-1;text) from .quiz.contestants;
    /exec -25!(handle;(-1;text)) from .quiz.contestants;
    .quiz.blockAnswers:0b;
    };

// Contestants fill this up incrementally
// Answers logged against name in case user gets disconnected and rejoins with a different handle
.quiz.answers:([questionNumber:1#0N; name:1#`] answer:1#(::); correct:1#0b);

// Contestants call this
answer:{[ans]
    if[.quiz.blockAnswers;
        neg[.z.w](-1;"Sorry, not taking answers right now!");
        :()];
    if[not type[ans] in .quiz.questions[.quiz.questionNumber;`answerTypes];
        neg[.z.w](-1;"Wrong data type! Please try again.");
        :()];
    `.quiz.answers upsert `questionNumber`name`answer!(.quiz.questionNumber;(.quiz.contestants?.z.w)`name;ans);
    neg[.z.w](-1;"Answer submitted!");
    nAnswers:count select from .quiz.answers where questionNumber=.quiz.questionNumber;
    -1 (string nAnswers), " answer", $[1=nAnswers;"";"s"], " received";
    };

// Host calls this after all answers are in
showAnswer:{[]
    .quiz.blockAnswers:1b;
    question:.quiz.questions[.quiz.questionNumber];
    answers:select from .quiz.answers where questionNumber=.quiz.questionNumber;
    answers:update correct:question[`checkFunction][answer;question[`expAnswer]] from answers;
    // Message for server and all contestants
    -1 text:"\n" sv (
        "\n\nCorrect answer:";
        .Q.s question[`expAnswer];
        "Contestant answers:";
        .Q.s 2! `answer`contestants`correct# 0! select contestants:count i by answer, correct from answers);
    exec neg[handle] @\: (-1;text) from .quiz.contestants;
    // Personalised message for each contestant that answered
    exec neg[handle] @' enlist[-1;] each {"\n" sv (
        "Your answer:";
        .Q.s x;
        ("Better luck next time!";"Well done!") y)}'[answer;correct] from answers lj .quiz.contestants;
    `.quiz.answers upsert answers;
    };

// Can check this any time
leaderboard:{[]
    desc select score:sum correct by name from .quiz.answers ij .quiz.contestants
    };

// Restrict requests from non-host users
.z.pg:.z.ps:{[x]
    if[not .z.w in .quiz.hosts;
        if[@[{not `answer ~ first x};x;1b];
            neg[.z.w](-1;"Operation not allowed: ",.Q.s1[x],"\nTry: [handle] (`answer;[your answer])");
            :()]];
    value x
    };

// Welcome message
-1 "
    Welcome to the quiz!

    To connect to the quiz server, start a q session and open a handle:
    h: hopen `::",string[.quiz.port],":[your name]
    Example:
    h: hopen `::",string[.quiz.port],":Bob

    To answer a question, call the answer function on the server:
    h (`answer; [your answer])
    Example:
    h (`answer; `A)
    ";
