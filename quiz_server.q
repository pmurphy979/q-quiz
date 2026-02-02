/
Quiz server

How to use:
1. Host loads this script in a q session and shares the window in a Teams call / meeting room screen
   e.g. q quiz_server.q -p 9715
2. Host connects from their own private q session with the secret password (see below)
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

// Set this with e.g. raze string md5 "my secret password"
.quiz.hostPassword:"06405446f73ec9a2d6dc70f1289a18ba";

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
    // Names must have at least 2 characters
    if[2>count string name;
        :0b];
    // Quiz host connects with a secret password and has no .z.pg/.z.ps restrictions
    if[.quiz.hostPassword ~ raze string md5 password;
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

// Host fills this incrementally by calling askQuestion
// Start with a dummy row with generic nulls for columns with mixed types
.quiz.questions:([questionNumber:1#0N] text:enlist""; answerTypes:enlist`short$(); expAnswer:1#(::); checkFunction:1#(::));

/
Host calls this to ask a question
args:
  text: Question string to display on the server and each contestant's console; recommended max width is ~100
  answerTypes: Atom or list of allowable data types for contestant answers; use an empty list for no restriction
  expAnswer: Correct/model answer displayed by showAnswer and passed to checkFunction; can be any data type
  checkFunction: Lambda that takes two arguments:
      expAnswer
      answers: unkeyed table with columns `answer (contestant answers) and `handle (contestant handles, if IPC required)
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

// Host can call this to undo the last askQuestion call
// e.g. if there was a mistake in the question or the same question was asked twice
unaskQuestion:{[]
    if[.quiz.blockAnswers;
        neg[.z.w](-1;"unaskQuestion can only be called after calling askQuestion");
        :()];
    .quiz.blockAnswers:1b;
    delete from `.quiz.questions where questionNumber=.quiz.questionNumber;
    delete from `.quiz.answers where questionNumber=.quiz.questionNumber;
    .quiz.questionNumber-:1;
    -1 text:"\n\nWoops... Ignore that.\n\n";
    exec neg[handle] @\: (-1;text) from .quiz.contestants;
    };

// Contestants add answers here by calling the answer function
// Answers are logged against name in case user gets disconnected and rejoins with a different handle
// correct and streak are calculated when the host calls the showAnswer function
.quiz.answers:([questionNumber:1#0N; name:1#`] answer:1#(::); correct:1#0b; streak:1#0N);

// Contestants call this (they can call it multiple times to change their answer)
answer:{[ans]
    if[.quiz.blockAnswers;
        neg[.z.w](-1;"Sorry, not taking answers right now!");
        :()];
    if[(not type[ans] in types) and count types:.quiz.questions[.quiz.questionNumber;`answerTypes];
        neg[.z.w](-1;"Wrong data type! Please try again.");
        :()];
    `.quiz.answers upsert `questionNumber`name`answer!(.quiz.questionNumber;(.quiz.contestants?.z.w)`name;ans);
    neg[.z.w](-1;"Answer submitted!");
    nAnswers:count select from .quiz.answers where questionNumber=.quiz.questionNumber;
    -1 (string nAnswers), " answer", $[1=nAnswers;"";"s"], " received";
    };

// Increasingly drastic congratulations for right answers
.quiz.streaks:(
    "Correct!";
    "Two in a row!";
    "You're on a roll!";
    "You're sucking diesel!";
    "You're on fire!")

// Cliche motivational phrases for wrong answers
.quiz.motivators:(
    "Better luck next time!";
    "What doesn't kill you makes you stronger";
    "Live, laugh, love";
    "You miss 100% of the shots you don't take";
    "Keep calm and carry on";
    "Shoot for the moon - even if you miss, you'll land among the stars";
    "Everything happens for a reason";
    "If life gives you lemons, make lemonade";
    "The journey of a thousand miles begins with a single step";
    "You have to look through the rain to see the rainbow";
    "Live every day like it's your last";
    "Dance like nobody is watching";
    "It takes more muscles to frown than it does to smile";
    "If you can dream it, you can do it";
    "Pain is weakness leaving the body";
    "Time heals all wounds");

// Host calls this after all answers are in
// Tallies scores and displays answers for discussion
showAnswer:{[]
    .quiz.blockAnswers:1b;
    question:.quiz.questions[.quiz.questionNumber];
    answers:select questionNumber, name, answer from .quiz.answers where questionNumber=.quiz.questionNumber;
    answers:update correct:question[`checkFunction][question[`expAnswer];answers lj .quiz.contestants] from answers;
    answers:answers lj 1! select name, streak from .quiz.answers where questionNumber=.quiz.questionNumber-1;
    answers:update streak:correct+correct*0^streak from answers;
    `.quiz.answers upsert answers;
    // Message for server and all contestants (temporarily reduce console size since answers might be big)
    consoleSize:system "c";
    system "c 100 100";
    -1 text:"\n" sv (
        "\n\nContestant answers:";
        .Q.s select name, correct, answer from answers;
        "Correct answer:";
        .Q.s question[`expAnswer]);
    exec neg[handle] @\: (-1;text) from .quiz.contestants;
    system "c ", " " sv string consoleSize;
    // Personalised message for each contestant that answered
    exec neg[handle] @' enlist[-1;] each {
        $[x;.quiz.streaks x-1;rand .quiz.motivators]
        } each streak & count .quiz.streaks from answers ij .quiz.contestants;
    };

// Can check this any time
leaderboard:{[]
    -1 text:"\n" sv (
        "\n\nLEADERBOARD:";
        .Q.s desc select score:sum correct by name from .quiz.answers where not null name);
    exec neg[handle] @\: (-1;text) from .quiz.contestants;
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
