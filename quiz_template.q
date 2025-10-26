/
Quiz question sheet

How to use:
1. Make a copy of this script (somewhere where the contestants won't see it!)
2. Assign some questions at the bottom to unique variables, e.g. q1, q2,...
   (add any dependencies to the pre-quiz setup at the top)
3. At the start of the quiz, host loads the script into their private q process (see quiz_server.q)
\



/////////////////////////// Pre-quiz setup ///////////////////////////


simpleCheck:{[answers;expAnswer]
    expAnswer ~/: answers
    };

singleChoiceCheck:{[answers;expAnswer]
    expAnswer ~/: upper answers
    };

multiChoiceCheck:{[answers;expAnswer]
    expAnswer ~/: asc each distinct each upper answers
    };

functionCheck:{[args;answers;expAnswer]
    .[expAnswer;args] ~/: .[;args;()] each answers
    };




/////////////////////////// Questions ///////////////////////////



q1: `text`answerTypes`expAnswer`checkFunction!(
    "
        Which attribute is normally applied to the sym column in a RDB?

        Give your answer as a symbol containing a single letter
        ";
    -11h;
    `g;
    simpleCheck);



q2: `text`answerTypes`expAnswer`checkFunction!(
    "
        Which of these commands will save the data in table tab to partition
        2025.01.01 in directory ./hdb/ with a p attribute on the sym column?

        (A) .Q.dpft[2025.01.01;`sym;`:hdb;`tab]
        (B) .Q.dpft[`:hdb;2025.01.01;`sym;`tab]
        (C) .Q.hdpf[`:hdb;2025.01.01;`sym;`tab]
        (D) .Q.hdpf[`:hdb;2025.01.01;`tab;`sym]

        Give your answer as a symbol (e.g. `A)
        ";
    -11h;
    `B;
    singleChoiceCheck);



q3: `text`answerTypes`expAnswer`checkFunction!(
    "
        Which of these happen when you load a database with \"\\l hdb\"?

        (A) All existing data/variables are cleared from the current workspace
        (B) The current working changes directory to ./hdb/
        (C) All the files in ./hdb/ are loaded recursively
        (D) All the files in ./hdb/ are mapped into memory

        Give TWO answers as a list of symbols (e.g. `A`B)
        ";
    11h;
    `B`C;
    multiChoiceCheck);



q4: `text`answerTypes`expAnswer`checkFunction!(
    "
        Define a function to load the file `:/home/shared/trades.csv
        so that the resulting table has meta:

        c    | t f a
        -----| -----
        time | p    
        sym  | s    
        src  | c    
        price| f    
        size | i

        Give your answer as a lambda that takes a symbol file path as an argument
        ";
    100h;
    {("PSCFI";enlist csv) 0: x};
    functionCheck[enlist `:/home/shared/trades.csv]);


