window.BENCHMARK_DATA = {
  "lastUpdate": 1797752882478,
  "repoUrl": "https://github.com/dowdiness/js_engine",
  "entries": {
    "Benchmark": [
      {
        "commit": {
          "author": {
            "name": "Koji Ishimoto",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "Koji Ishimoto",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "id": "1e78b68688e97f252cd8db44dba3eb8dd4c898df",
          "message": "Add JS startup benchmark staging",
          "timestamp": "2026-05-26T09:01:43Z",
          "url": "https://github.com/dowdiness/js_engine/commit/1e78b68688e97f252cd8db44dba3eb8dd4c898df"
        },
        "date": 1779791089702,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 2.5521618532000003,
            "unit": "ms",
            "extra": "category=regression, cv=2.8%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.0317288471000007,
            "unit": "ms",
            "extra": "category=regression, cv=22.9%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.27155319040000103,
            "unit": "ms",
            "extra": "category=regression, cv=1.7%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 18477.518264399994,
            "unit": "ms",
            "extra": "category=regression, cv=0.1%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 18.76678774999891,
            "unit": "ms",
            "extra": "category=regression, cv=7.3%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 24.913470600001165,
            "unit": "ms",
            "extra": "category=component, cv=13.0%, noisy=false"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 37.93905080000066,
            "unit": "ms",
            "extra": "category=component, cv=4.4%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_conversion/closure_factory",
            "value": 18.148771483334226,
            "unit": "ms",
            "extra": "category=component, cv=7.9%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 851.31939912499,
            "unit": "ms",
            "extra": "category=component, cv=0.1%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 8.647614849999567,
            "unit": "ms",
            "extra": "category=component, cv=5.3%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 3.339499360000191,
            "unit": "ms",
            "extra": "category=component, cv=7.4%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.027028857133341563,
            "unit": "ms",
            "extra": "category=workflow, cv=0.4%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.02593137317499968,
            "unit": "ms",
            "extra": "category=workflow, cv=4.1%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 33.73886359999888,
            "unit": "ms",
            "extra": "category=workflow, cv=10.4%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_conversion/evaluate",
            "value": 12.972452320000741,
            "unit": "ms",
            "extra": "category=workflow, cv=7.6%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.47472249066670574,
            "unit": "ms",
            "extra": "category=workflow, cv=5.7%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "73a81758bc1bcf7497825c18ed0869b7b381faf3",
          "message": "Add JS startup benchmark staging (#154)",
          "timestamp": "2026-05-26T14:39:30Z",
          "url": "https://github.com/dowdiness/js_engine/commit/73a81758bc1bcf7497825c18ed0869b7b381faf3"
        },
        "date": 1779806787476,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 2.5199996844,
            "unit": "ms",
            "extra": "category=regression, cv=2.7%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03179153540000023,
            "unit": "ms",
            "extra": "category=regression, cv=19.5%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.26887878920000224,
            "unit": "ms",
            "extra": "category=regression, cv=4.9%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 18118.0018664,
            "unit": "ms",
            "extra": "category=regression, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 19.18037424999784,
            "unit": "ms",
            "extra": "category=regression, cv=8.0%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 25.256127100004232,
            "unit": "ms",
            "extra": "category=component, cv=13.2%, noisy=false"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 40.05468106666716,
            "unit": "ms",
            "extra": "category=component, cv=5.1%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_conversion/closure_factory",
            "value": 19.44868771666612,
            "unit": "ms",
            "extra": "category=component, cv=5.8%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 831.849402625001,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 8.974823649999841,
            "unit": "ms",
            "extra": "category=component, cv=4.1%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 3.469438250000239,
            "unit": "ms",
            "extra": "category=component, cv=7.5%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.027124610866672207,
            "unit": "ms",
            "extra": "category=workflow, cv=0.8%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.02548473109999904,
            "unit": "ms",
            "extra": "category=workflow, cv=3.5%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 34.5021149999986,
            "unit": "ms",
            "extra": "category=workflow, cv=10.5%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_conversion/evaluate",
            "value": 13.868522800000212,
            "unit": "ms",
            "extra": "category=workflow, cv=7.1%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.48684197799995316,
            "unit": "ms",
            "extra": "category=workflow, cv=8.1%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "88bf3b801cb2572b59bc881102a7eb7e3d18bb2a",
          "message": "Skip unneeded bytecode arguments object setup (#172)",
          "timestamp": "2026-05-30T14:54:39Z",
          "url": "https://github.com/dowdiness/js_engine/commit/88bf3b801cb2572b59bc881102a7eb7e3d18bb2a"
        },
        "date": 1780188638923,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 2.9327739408000006,
            "unit": "ms",
            "extra": "category=regression, cv=3.1%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.032071612900002024,
            "unit": "ms",
            "extra": "category=regression, cv=22.4%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.2726860147999999,
            "unit": "ms",
            "extra": "category=regression, cv=7.9%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 20698.8133462,
            "unit": "ms",
            "extra": "category=regression, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 19.03794887500044,
            "unit": "ms",
            "extra": "category=regression, cv=5.4%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 28.000065299996642,
            "unit": "ms",
            "extra": "category=component, cv=15.2%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 40.80674443333312,
            "unit": "ms",
            "extra": "category=component, cv=4.7%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_conversion/closure_factory",
            "value": 39.691017483333425,
            "unit": "ms",
            "extra": "category=component, cv=7.5%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 20.89668468333257,
            "unit": "ms",
            "extra": "category=component, cv=4.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 60.05496815555573,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 49.6488829777796,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 67.3337282666652,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 57.31357606666472,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 17.620243999998397,
            "unit": "ms",
            "extra": "category=component, cv=2.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 26.833941266667615,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 757.7080942499961,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 9.19145073333299,
            "unit": "ms",
            "extra": "category=component, cv=16.3%, noisy=true"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 3.6558807199998404,
            "unit": "ms",
            "extra": "category=component, cv=9.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.027159118533336246,
            "unit": "ms",
            "extra": "category=workflow, cv=1.0%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.02608834146249901,
            "unit": "ms",
            "extra": "category=workflow, cv=5.6%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 37.77844580000092,
            "unit": "ms",
            "extra": "category=workflow, cv=6.7%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_conversion/evaluate",
            "value": 35.958987379999016,
            "unit": "ms",
            "extra": "category=workflow, cv=4.1%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.021020910500005516,
            "unit": "ms",
            "extra": "category=workflow, cv=18.5%, noisy=true"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 16.297108880000017,
            "unit": "ms",
            "extra": "category=workflow, cv=7.0%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.4915735113333211,
            "unit": "ms",
            "extra": "category=workflow, cv=6.9%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "cc8acaf7530f35f13900a69bea5e082788567a9d",
          "message": "Redesign benchmark dashboard (#174)",
          "timestamp": "2026-05-31T02:59:44Z",
          "url": "https://github.com/dowdiness/js_engine/commit/cc8acaf7530f35f13900a69bea5e082788567a9d"
        },
        "date": 1780197363485,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 2.5504692884000004,
            "unit": "ms",
            "extra": "category=regression, cv=2.3%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03216671170000116,
            "unit": "ms",
            "extra": "category=regression, cv=34.9%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.27066605640000124,
            "unit": "ms",
            "extra": "category=regression, cv=2.3%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 18123.1649094,
            "unit": "ms",
            "extra": "category=regression, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 18.352014125004644,
            "unit": "ms",
            "extra": "category=regression, cv=9.5%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 25.63160489999573,
            "unit": "ms",
            "extra": "category=component, cv=14.3%, noisy=false"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 37.5296159000005,
            "unit": "ms",
            "extra": "category=component, cv=5.8%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_conversion/closure_factory",
            "value": 35.76563096666747,
            "unit": "ms",
            "extra": "category=component, cv=8.7%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 19.236351450000555,
            "unit": "ms",
            "extra": "category=component, cv=5.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 56.64853657777808,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 46.048699177776385,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 66.23589766666733,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 56.63469599999953,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 17.214545466666138,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 24.59704775555486,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 813.4831226249953,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 8.461984600000628,
            "unit": "ms",
            "extra": "category=component, cv=6.4%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 3.365604470001126,
            "unit": "ms",
            "extra": "category=component, cv=8.0%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.02691120453332745,
            "unit": "ms",
            "extra": "category=workflow, cv=0.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.025642681887499564,
            "unit": "ms",
            "extra": "category=workflow, cv=3.2%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 31.992158199998084,
            "unit": "ms",
            "extra": "category=workflow, cv=1.9%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_conversion/evaluate",
            "value": 31.686002199999347,
            "unit": "ms",
            "extra": "category=workflow, cv=4.6%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.02214187249999183,
            "unit": "ms",
            "extra": "category=workflow, cv=25.7%, noisy=true"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 13.681126840000797,
            "unit": "ms",
            "extra": "category=workflow, cv=6.4%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.4723195573332875,
            "unit": "ms",
            "extra": "category=workflow, cv=7.6%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "41d20d74392b55f65d9729ef75c5dc53402f90db",
          "message": "Show commit dates and compact benchmark dashboard (#175)\n\n* Show commit dates on benchmark charts\n\n* Compact benchmark dashboard mobile layout\n\n* Clarify benchmark dashboard copy\n\n* Minimize benchmark dashboard hero\n\n* Remove benchmark dashboard hero copy\n\n* Flatten benchmark dashboard header",
          "timestamp": "2026-05-31T05:56:59Z",
          "url": "https://github.com/dowdiness/js_engine/commit/41d20d74392b55f65d9729ef75c5dc53402f90db"
        },
        "date": 1780207294171,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 3.0808897079999995,
            "unit": "ms",
            "extra": "category=regression, cv=5.2%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.028726946399998808,
            "unit": "ms",
            "extra": "category=regression, cv=23.2%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.24884907919999968,
            "unit": "ms",
            "extra": "category=regression, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 20805.853481,
            "unit": "ms",
            "extra": "category=regression, cv=0.1%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 17.372196250002162,
            "unit": "ms",
            "extra": "category=regression, cv=10.1%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 26.654592800006505,
            "unit": "ms",
            "extra": "category=component, cv=11.5%, noisy=false"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 39.176559283333084,
            "unit": "ms",
            "extra": "category=component, cv=5.4%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_conversion/closure_factory",
            "value": 39.12990701666713,
            "unit": "ms",
            "extra": "category=component, cv=8.2%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 20.057311400000376,
            "unit": "ms",
            "extra": "category=component, cv=5.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 57.70871071111049,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 46.9615659999991,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 58.986666488889355,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 55.874049022222685,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 16.710230777775482,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 24.349033755555542,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 757.2784748749982,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 8.239586550000727,
            "unit": "ms",
            "extra": "category=component, cv=3.6%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 3.4203498100006255,
            "unit": "ms",
            "extra": "category=component, cv=7.1%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.02696343093333028,
            "unit": "ms",
            "extra": "category=workflow, cv=0.8%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.026729519212500236,
            "unit": "ms",
            "extra": "category=workflow, cv=2.9%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 33.991401299997236,
            "unit": "ms",
            "extra": "category=workflow, cv=9.5%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_conversion/evaluate",
            "value": 34.02888345999963,
            "unit": "ms",
            "extra": "category=workflow, cv=4.8%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.021028417000023177,
            "unit": "ms",
            "extra": "category=workflow, cv=19.4%, noisy=true"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 14.237608469999978,
            "unit": "ms",
            "extra": "category=workflow, cv=5.8%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.4710240193333593,
            "unit": "ms",
            "extra": "category=workflow, cv=5.3%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "41d20d74392b55f65d9729ef75c5dc53402f90db",
          "message": "Show commit dates and compact benchmark dashboard (#175)\n\n* Show commit dates on benchmark charts\n\n* Compact benchmark dashboard mobile layout\n\n* Clarify benchmark dashboard copy\n\n* Minimize benchmark dashboard hero\n\n* Remove benchmark dashboard hero copy\n\n* Flatten benchmark dashboard header",
          "timestamp": "2026-05-31T05:56:59Z",
          "url": "https://github.com/dowdiness/js_engine/commit/41d20d74392b55f65d9729ef75c5dc53402f90db"
        },
        "date": 1780208828754,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 3.0041476555999997,
            "unit": "ms",
            "extra": "category=regression, cv=2.1%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03416348659999802,
            "unit": "ms",
            "extra": "category=regression, cv=28.6%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.2801476339999951,
            "unit": "ms",
            "extra": "category=regression, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 21103.6872556,
            "unit": "ms",
            "extra": "category=regression, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 20.408197125008883,
            "unit": "ms",
            "extra": "category=regression, cv=2.9%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 29.26384609999368,
            "unit": "ms",
            "extra": "category=component, cv=13.1%, noisy=false"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 41.24140648333268,
            "unit": "ms",
            "extra": "category=component, cv=5.6%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_conversion/closure_factory",
            "value": 39.96862853333441,
            "unit": "ms",
            "extra": "category=component, cv=8.6%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 22.080464533333725,
            "unit": "ms",
            "extra": "category=component, cv=5.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 50.80910162222248,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 44.97671351111171,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 62.19324248889008,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 54.56687913333169,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 18.124295111112428,
            "unit": "ms",
            "extra": "category=component, cv=3.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 24.744472133332682,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 968.0104426250036,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 10.251999883334793,
            "unit": "ms",
            "extra": "category=component, cv=2.9%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 3.889986580001132,
            "unit": "ms",
            "extra": "category=component, cv=7.5%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.02711953573333255,
            "unit": "ms",
            "extra": "category=workflow, cv=0.6%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.025386370125000023,
            "unit": "ms",
            "extra": "category=workflow, cv=3.4%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 36.70052800000413,
            "unit": "ms",
            "extra": "category=workflow, cv=11.7%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_conversion/evaluate",
            "value": 35.02300048000063,
            "unit": "ms",
            "extra": "category=workflow, cv=4.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.02189006816666612,
            "unit": "ms",
            "extra": "category=workflow, cv=27.8%, noisy=true"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 15.610252220000257,
            "unit": "ms",
            "extra": "category=workflow, cv=6.2%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.4739115953333675,
            "unit": "ms",
            "extra": "category=workflow, cv=6.4%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "87d8abe7e0a14d3b7caed1beac842f9acc788573",
          "message": "Improve benchmark dashboard scanning (#176)",
          "timestamp": "2026-05-31T08:45:05Z",
          "url": "https://github.com/dowdiness/js_engine/commit/87d8abe7e0a14d3b7caed1beac842f9acc788573"
        },
        "date": 1780217383962,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 2.5261097843999987,
            "unit": "ms",
            "extra": "category=regression, cv=3.7%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03283220709999988,
            "unit": "ms",
            "extra": "category=regression, cv=31.3%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.2843842588000007,
            "unit": "ms",
            "extra": "category=regression, cv=6.0%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 18730.9052634,
            "unit": "ms",
            "extra": "category=regression, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 16.172026000000187,
            "unit": "ms",
            "extra": "category=regression, cv=6.0%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 26.72022939999588,
            "unit": "ms",
            "extra": "category=component, cv=13.8%, noisy=false"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 41.3490552666665,
            "unit": "ms",
            "extra": "category=component, cv=4.8%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_conversion/closure_factory",
            "value": 40.46587693333374,
            "unit": "ms",
            "extra": "category=component, cv=8.5%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 21.84493461666619,
            "unit": "ms",
            "extra": "category=component, cv=5.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 59.523637533335325,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 48.898303066667474,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 63.92308135555552,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 57.85351699999884,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 18.259806599999617,
            "unit": "ms",
            "extra": "category=component, cv=2.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 22.933388155555196,
            "unit": "ms",
            "extra": "category=component, cv=1.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 63.25962722222126,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 52.739023999999816,
            "unit": "ms",
            "extra": "category=component, cv=1.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 19.46227964444358,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 15.214947777777626,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 15.578837777775737,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 907.6307461249999,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 8.959287816666379,
            "unit": "ms",
            "extra": "category=component, cv=4.0%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 3.4620466699995447,
            "unit": "ms",
            "extra": "category=component, cv=9.8%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.02756359386666832,
            "unit": "ms",
            "extra": "category=workflow, cv=0.9%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.02685565704999863,
            "unit": "ms",
            "extra": "category=workflow, cv=3.6%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 36.75022620000236,
            "unit": "ms",
            "extra": "category=workflow, cv=10.9%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_conversion/evaluate",
            "value": 35.446575760000556,
            "unit": "ms",
            "extra": "category=workflow, cv=4.8%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.02258107533333047,
            "unit": "ms",
            "extra": "category=workflow, cv=27.8%, noisy=true"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 15.534427780000552,
            "unit": "ms",
            "extra": "category=workflow, cv=5.0%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.4886705500000001,
            "unit": "ms",
            "extra": "category=workflow, cv=4.9%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "7c7f102f92d011bfb79f2162188b2e37752ffc42",
          "message": "Fix live Array iterator semantics (#274)\n\n* Fix live Array iterator semantics\n\n* Use enum source for Array iterator kind\n\n* Refactor Array iterator construction helpers",
          "timestamp": "2026-06-07T05:44:26Z",
          "url": "https://github.com/dowdiness/js_engine/commit/7c7f102f92d011bfb79f2162188b2e37752ffc42"
        },
        "date": 1780814130167,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.399875991600001,
            "unit": "ms",
            "extra": "category=regression, cv=7.8%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.031935156000000006,
            "unit": "ms",
            "extra": "category=regression, cv=27.7%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.2661626111999988,
            "unit": "ms",
            "extra": "category=regression, cv=2.8%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 15568.206102600001,
            "unit": "ms",
            "extra": "category=regression, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 14.33809837499939,
            "unit": "ms",
            "extra": "category=regression, cv=3.7%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.001868894221999945,
            "unit": "ms",
            "extra": "category=component, cv=5.0%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.2537532979997632,
            "unit": "ms",
            "extra": "category=component, cv=10.9%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0005300860179999142,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00017964420320002827,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.00002784744724000106,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 23.592482399998698,
            "unit": "ms",
            "extra": "category=component, cv=22.1%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 32.698906633333536,
            "unit": "ms",
            "extra": "category=component, cv=7.2%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_conversion/closure_factory",
            "value": 30.547068416668726,
            "unit": "ms",
            "extra": "category=component, cv=7.8%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 18.97846178333275,
            "unit": "ms",
            "extra": "category=component, cv=6.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 24.417567688889626,
            "unit": "ms",
            "extra": "category=component, cv=2.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 36.0261694222223,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 35.66654666666679,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 38.59783657777847,
            "unit": "ms",
            "extra": "category=component, cv=1.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 16.632381933332525,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 21.92909437777643,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 45.12268584444407,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 42.215171244443624,
            "unit": "ms",
            "extra": "category=component, cv=1.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 18.702605622222315,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 12.713855777777889,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 13.692106977778412,
            "unit": "ms",
            "extra": "category=component, cv=3.0%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1038.1454066250044,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 8.915286483333329,
            "unit": "ms",
            "extra": "category=component, cv=3.9%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.1799451600009343,
            "unit": "ms",
            "extra": "category=component, cv=13.8%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.028162477400000597,
            "unit": "ms",
            "extra": "category=workflow, cv=0.9%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.025919158449998935,
            "unit": "ms",
            "extra": "category=workflow, cv=4.5%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 27.53303639999067,
            "unit": "ms",
            "extra": "category=workflow, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_conversion/evaluate",
            "value": 26.980007710000212,
            "unit": "ms",
            "extra": "category=workflow, cv=4.5%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.020514073833323595,
            "unit": "ms",
            "extra": "category=workflow, cv=21.7%, noisy=true"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 13.915317069998997,
            "unit": "ms",
            "extra": "category=workflow, cv=5.5%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.48346938133338696,
            "unit": "ms",
            "extra": "category=workflow, cv=7.1%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "d5f5c0feec17f9ba18af6cbb291cd20bec6b684c",
          "message": "arch(stage7): route bytecode literal accumulator paths through runtime ops (#333)\n\nStage 7 of the architecture redesign (object/array creation operations).\nMove the bytecode VM's incremental literal-accumulator paths off direct\nrepresentation mutation and onto new @runtime operations.\n\n- Add 4 runtime ops in interpreter/runtime/eval_expr.mbt:\n  apply_object_literal_static_data_property, apply_array_literal_element,\n  apply_array_literal_spread, apply_array_literal_hole. They mirror the\n  existing apply_object_literal_* family.\n- Migrate ObjectSetStatic / ArrayPushValue / ArrayPushSpread / ArrayPushHole\n  in compiler/bytecode_vm.mbt onto those ops. ObjectSetStatic gets a\n  dedicated naming-free op (NOT apply_object_literal_data_property) because\n  SetFunctionName is a separate instruction; interp.spread_iterable stays in\n  the VM so interpreter semantics do not leak into the runtime ops.\n- Drop the 4 now-dead bytecode_vm.mbt entries from\n  scripts/architecture_representation_access.json\n  (representation-access audit: 1577 -> 1567 classified accesses; all direct\n  representation access removed from the compiler's literal paths).\n- Add 4 equivalence tests to compiler/bytecode_test.mbt per the issue #330\n  per-migration harness obligation (mixed value/hole/spread accumulator,\n  hole-falls-through-to-prototype, computed-key + static-data ordering,\n  method + static-data evaluation order).\n\nSurfaced two Stage-7 design decisions as issues #331 (SourceKind /\npreparation-input encoding) and #332 (static_semantics cohesion convention);\nneither is touched by this slice.\n\nCo-authored-by: Claude Opus 4.8 (1M context) <noreply@anthropic.com>",
          "timestamp": "2026-06-13T04:27:13Z",
          "url": "https://github.com/dowdiness/js_engine/commit/d5f5c0feec17f9ba18af6cbb291cd20bec6b684c"
        },
        "date": 1781326028057,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.3649511203999998,
            "unit": "ms",
            "extra": "category=regression, cv=3.7%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.030495824299999814,
            "unit": "ms",
            "extra": "category=regression, cv=24.6%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.26990338759999977,
            "unit": "ms",
            "extra": "category=regression, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 15117.808278200002,
            "unit": "ms",
            "extra": "category=regression, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 14.939459875002285,
            "unit": "ms",
            "extra": "category=regression, cv=6.1%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0019367590039999624,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.3908523919999711,
            "unit": "ms",
            "extra": "category=component, cv=10.8%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0005657891449999588,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00015834052200001895,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000026171621299999818,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 21.55982039999799,
            "unit": "ms",
            "extra": "category=component, cv=21.4%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 29.565127666666616,
            "unit": "ms",
            "extra": "category=component, cv=3.8%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 28.889896383332957,
            "unit": "ms",
            "extra": "category=component, cv=10.2%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 16.194340950001305,
            "unit": "ms",
            "extra": "category=component, cv=6.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 21.03674028888927,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 34.92867831110877,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 35.109183644445146,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 34.36433531110977,
            "unit": "ms",
            "extra": "category=component, cv=2.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 17.43236704444474,
            "unit": "ms",
            "extra": "category=component, cv=2.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 20.631105155554053,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 42.673346288888325,
            "unit": "ms",
            "extra": "category=component, cv=2.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 40.112620066667056,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 17.791108222222988,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 14.267341933332178,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 14.741132488890113,
            "unit": "ms",
            "extra": "category=component, cv=3.3%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 993.9437046249986,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 7.3596199666668936,
            "unit": "ms",
            "extra": "category=component, cv=3.1%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.21327764000016,
            "unit": "ms",
            "extra": "category=component, cv=16.5%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.028155363133328504,
            "unit": "ms",
            "extra": "category=workflow, cv=4.5%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.02589529731250077,
            "unit": "ms",
            "extra": "category=workflow, cv=3.2%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 27.397469800000543,
            "unit": "ms",
            "extra": "category=workflow, cv=12.6%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 25.22136464999931,
            "unit": "ms",
            "extra": "category=workflow, cv=4.8%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.02101370616666099,
            "unit": "ms",
            "extra": "category=workflow, cv=22.1%, noisy=true"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 10.670627799999203,
            "unit": "ms",
            "extra": "category=workflow, cv=1.0%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.47170434266670297,
            "unit": "ms",
            "extra": "category=workflow, cv=5.4%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "539fc411d42876c7abf562c0f7e7bceb688d1bda",
          "message": "arch(stage8): static-attach helpers and typed internal-slot accessors (#345)\n\n* Add runtime static attach helpers\n\nIntroduce builtin_install.mbt (install_builtin_method/accessor/non_writable/frozen_data\nand their symbol-keyed counterparts) and internal_slots.mbt (typed-read/write helpers for\ninternal slot properties stored in PropertyBag). These form the static-attach API surface\nthat downstream tasks will migrate stdlib callers onto.\n\nCo-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>\n\n* Remove stdlib builtin install helper\n\nDelete builtin_install_helpers.mbt and replace all builtin_method_desc()\ncalls across stdlib with inline PropDescriptor literals. Migrate the one\ninstall_builtin_method() call in builtins_string.mbt to @runtime.install_builtin_method.\n\nCo-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>\n\n* Migrate error constructor static attach\n\nReplace raw bag.properties/bag.descriptors double-writes for the\nErrorType.prototype.constructor back-link in register_error_ctor and\nregister_aggregate_error_ctor with @runtime.install_builtin_method.\n\nAlso sync architecture_representation_access.json: update stale\nfingerprints/counts from earlier branch tasks, remove deleted\nbuiltin_install_helpers.mbt entries, and add missing\nbuiltins_iterator.mbt:runtime-prop-descriptor-type entry.\n\nCo-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>\n\n* arch(stage8): migrate ArrayBuffer static-attach to runtime install helpers\n\nReplace raw bag.properties/bag.descriptors writes for:\n- ArrayBuffer.prototype.constructor link → install_builtin_method\n- ArrayBuffer[@@species] accessor → install_builtin_symbol_accessor\n\nReduces representation-bag-field allowlist count from 9 → 5 in\nscripts/architecture_representation_access.json.\n\nSymmetric-diff proof: ArrayBuffer test262 failing sets identical before/after\n(172/172 passed in both runs).\n\nCo-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>\n\n* Fix stale audit fingerprint for builtins_arraybuffer after constructor migration\n\n* arch(stage8): migrate Map and Set static-attach to runtime install helpers\n\nReplace direct .bag.symbol_properties/descriptors writes in map_iterator_next\nwith @runtime.get/set_map_iterator_* ops, and replace Map/Set prototype symbol\ninstalls (Symbol.iterator, Symbol.toStringTag), constructor.prototype links, and\nprototype.constructor back-links with @runtime.install_builtin_* helpers.\n\nAllowlist updated: representation-bag-field builtins_map_set.mbt 24 -> 3.\n\n* Fix stale audit fingerprint for builtins_map_set after iterator migration\n\n* arch(stage8): migrate core builtin static-attach to runtime install helpers\n\nReplace raw bag-field writes in builtins.mbt with @runtime helper calls:\n- Boolean.prototype.toString/.valueOf: bag.properties.get(\"[[BooleanData]]\")\n  → @runtime.get_boolean_data(data)\n- String.prototype.constructor / Boolean.prototype.constructor: raw\n  bag.properties + bag.descriptors writes → @runtime.install_builtin_method\n- Error.isError: extract func into named let, attach via install_builtin_method\n- RegExp.prototype on constructor: bag writes → install_builtin_frozen_data\n- Symbol.species on Array/RegExp/Map/Set: raw symbol_properties/descriptors\n  writes → install_builtin_symbol_accessor; drop now-unused species_desc variable\n\nNote: Function.prototype[Symbol.hasInstance] intentionally left as raw bag\nwrite — its descriptor is non-writable/non-configurable (frozen symbol data)\nand no install_builtin_symbol_frozen_data helper exists. No behavior change.\n\nRepresentation-bag-field count: 29 → 17 (-12 accesses)\nArchitecture audit: passes clean after fingerprint update.\nSymmetric-diff proof: Boolean/Function/RegExp/Error all identical.\n\nCo-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>\n\n* Fix stale audit fingerprint for builtins after core builtin migration\n\n* Migrate TypedArray static attach\n\nReplace all raw bag.properties.get(\"[[...]]\") internal-slot reads in\nbuiltins_typedarray.mbt with @runtime helper calls:\n- get_typedarray_array_length / get_typedarray_buffer_id\n- get_typedarray_byte_offset / get_typedarray_byte_length\n- get_typedarray_viewed_buffer\n- get_arraybuffer_byte_length / get_arraybuffer_id\n\nReplace raw bag write-backs for constructor back-links with\ninstall_builtin_method, and @@species symbol write with\ninstall_builtin_symbol_accessor.\n\nSymmetric-diff proof: TypedArray failing set identical before/after.\nArchitecture audit: representation-bag-field 66→3 (3 non-slot reads remain).\n\nCo-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>\n\n* Fix stale audit fingerprint for builtins_typedarray after slot migration\n\n* Complete Stage 8 static attach migration\n\nUpdate ROADMAP.md with latest test262 baseline from CI run 27483688641\n(tip 1f727c9, 2026-06-14): strict 95.3% / non-strict 94.0% P/E. Update\nunit test count to 2092, regression baseline delta to +3,567/+2,966, and\nadd Stage 8 PRs #335–#343 and architecture audit PRs #312/#314 to the\ndelta section.\n\nCo-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>\n\n* Document intentional raw write for Function.prototype @@hasInstance\n\n* refactor: promote builtin_method_desc to pub and remove inline descriptor literals\n\nThe Stage 8 migration deleted builtin_install_helpers.mbt, which had\nbuiltin_method_desc() as a stdlib-private helper. Subagents replaced its 8\ncall sites with repeated 7-line inline PropDescriptor literals rather than\npromoting the function. This commit restores the named abstraction:\n\n- Make builtin_method_desc() pub in interpreter/runtime/builtin_install.mbt\n- Replace 8 inline literals across builtins.mbt and builtins_map_set.mbt\n  with @runtime.builtin_method_desc()\n\nThe install helpers (install_builtin_method etc.) handle one-at-a-time\npost-construction installs. The batch-init pattern (Map[String,PropDescriptor]\npassed into ObjectData struct literals) genuinely needs the raw descriptor\nvalue — both call sites coexist by design.\n\nCo-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>\n\n* refactor(stdlib): replace inline PropDescriptor literals with builtin_method_desc()\n\nStage 8 migration deleted builtin_install_helpers.mbt but left ~30 call sites\nwith repeated 6-line PropDescriptor struct literals. This change:\n\n- Promotes builtin_method_desc() to pub in interpreter/runtime so stdlib can\n  call it directly for batch-init patterns (where install_builtin_method is\n  unavailable because the ObjectData struct doesn't exist yet)\n- Adds install_builtin_symbol_frozen_data() helper for frozen symbol-keyed\n  properties; uses it for Function.prototype[@@hasInstance] (ES §20.2.3.3\n  requires writable:false configurable:false, not the standard method desc)\n- Replaces all 30 remaining inline literals across 8 stdlib files with\n  @runtime.builtin_method_desc() or a shared local binding\n\nCo-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>\n\n---------\n\nCo-authored-by: Claude Sonnet 4.6 <noreply@anthropic.com>",
          "timestamp": "2026-06-14T05:32:43Z",
          "url": "https://github.com/dowdiness/js_engine/commit/539fc411d42876c7abf562c0f7e7bceb688d1bda"
        },
        "date": 1781419680771,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.1797696643999998,
            "unit": "ms",
            "extra": "category=regression, cv=5.0%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03167613599999959,
            "unit": "ms",
            "extra": "category=regression, cv=26.6%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.2652478248,
            "unit": "ms",
            "extra": "category=regression, cv=3.4%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 13254.200273400002,
            "unit": "ms",
            "extra": "category=regression, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 16.195887375000893,
            "unit": "ms",
            "extra": "category=regression, cv=27.1%, noisy=true"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0018141987119998661,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.1661992840000022,
            "unit": "ms",
            "extra": "category=component, cv=12.7%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0005681413919999758,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.0001619948423999711,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000026108849999999803,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 19.475222100000245,
            "unit": "ms",
            "extra": "category=component, cv=25.4%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 27.13049436666649,
            "unit": "ms",
            "extra": "category=component, cv=6.9%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 25.974495033333362,
            "unit": "ms",
            "extra": "category=component, cv=8.7%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 14.393648049999802,
            "unit": "ms",
            "extra": "category=component, cv=5.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 22.559347977778337,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 34.893509888889895,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 35.04326284444413,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 38.10423862222232,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 15.68908513333267,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 20.411537977776927,
            "unit": "ms",
            "extra": "category=component, cv=5.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 42.45865886666709,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 41.59683202222222,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 17.28476544444436,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 13.06622495555461,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 13.47516637777832,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 978.9243826249949,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 7.048582599999402,
            "unit": "ms",
            "extra": "category=component, cv=8.4%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 1.8039588300013567,
            "unit": "ms",
            "extra": "category=component, cv=14.4%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.027125098666669026,
            "unit": "ms",
            "extra": "category=workflow, cv=0.5%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.02642986196249985,
            "unit": "ms",
            "extra": "category=workflow, cv=2.7%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 25.174390999999012,
            "unit": "ms",
            "extra": "category=workflow, cv=12.1%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 22.81061899000022,
            "unit": "ms",
            "extra": "category=workflow, cv=4.3%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.02229539866667377,
            "unit": "ms",
            "extra": "category=workflow, cv=31.3%, noisy=true"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 9.410773369999953,
            "unit": "ms",
            "extra": "category=workflow, cv=1.9%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.4786830380000175,
            "unit": "ms",
            "extra": "category=workflow, cv=5.1%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "e914cb64b9b196b60aa765e18ad27890e17dec93",
          "message": "fix(lexer): regex/division disambiguation after } (#422)\n\nCloses #414\n\nFive-commit fix for regex/division disambiguation after :\n\n- Block vs expression context after : introduced  stack\n  tracking whether each  opens a statement block (declaration bodies, plain\n  blocks) vs an expression (object literals, fn/class expressions).\n- Ternary colon vs label/case colon: replaced scalar  counter\n  with a stack of brace-depths at each ; a  matches only when the depth\n  equals the stack top, so object-property colons in the consequent never\n  consume the ternary slot.\n- Nested class in extends: replaced three class-body-pending scalars with a\n  stack of (is_stmt_pos, paren_depth, brace_depth) tuples, so inner class\n  expressions in heritage clauses don't overwrite outer declaration state.\n- Arrow function bodies: split brace_is_block into two parallel arrays\n  (brace_is_block for closure context, brace_content_is_block for interior\n  context), removing Arrow from is_plain_block so arrow body  does not\n  enable a following  as regex.\n- class as property name: guard Class keyword dispatch with follows_dot and\n  in_object_literal checks so  does not push a stale pending\n  class body entry.",
          "timestamp": "2026-06-21T05:00:18Z",
          "url": "https://github.com/dowdiness/js_engine/commit/e914cb64b9b196b60aa765e18ad27890e17dec93"
        },
        "date": 1782025083894,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.1909902471999998,
            "unit": "ms",
            "extra": "category=regression, cv=5.4%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03613960969999992,
            "unit": "ms",
            "extra": "category=regression, cv=30.1%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.3013078152000003,
            "unit": "ms",
            "extra": "category=regression, cv=2.8%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 14418.370539800002,
            "unit": "ms",
            "extra": "category=regression, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 14.041157625000778,
            "unit": "ms",
            "extra": "category=regression, cv=10.8%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0019851204780000843,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.2359483400001192,
            "unit": "ms",
            "extra": "category=component, cv=9.1%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0004986391239999647,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00018266434359999264,
            "unit": "ms",
            "extra": "category=component, cv=3.8%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000027931852699999874,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 20.156251600001998,
            "unit": "ms",
            "extra": "category=component, cv=17.6%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 30.139295033333475,
            "unit": "ms",
            "extra": "category=component, cv=6.4%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 29.089381533333164,
            "unit": "ms",
            "extra": "category=component, cv=7.6%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 14.334837849999891,
            "unit": "ms",
            "extra": "category=component, cv=8.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 24.280099422221408,
            "unit": "ms",
            "extra": "category=component, cv=2.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 38.05952451111128,
            "unit": "ms",
            "extra": "category=component, cv=1.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 38.18722837777976,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 39.375147888889636,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 7.6925925111132925,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 11.569700333335076,
            "unit": "ms",
            "extra": "category=component, cv=3.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 46.14060153333315,
            "unit": "ms",
            "extra": "category=component, cv=4.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 42.31862928888942,
            "unit": "ms",
            "extra": "category=component, cv=2.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 8.735639733333503,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 13.680031355557084,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 15.41669797777884,
            "unit": "ms",
            "extra": "category=component, cv=2.6%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 6.36851556666564,
            "unit": "ms",
            "extra": "category=component, cv=10.6%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 832.3586149999901,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 7.730631233334135,
            "unit": "ms",
            "extra": "category=component, cv=4.5%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 1.9943949000001886,
            "unit": "ms",
            "extra": "category=component, cv=24.0%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.03104578346667306,
            "unit": "ms",
            "extra": "category=workflow, cv=1.5%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.026935453537498693,
            "unit": "ms",
            "extra": "category=workflow, cv=3.4%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 27.86180699999968,
            "unit": "ms",
            "extra": "category=workflow, cv=7.6%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 27.878015749999328,
            "unit": "ms",
            "extra": "category=workflow, cv=8.0%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.022246963166660864,
            "unit": "ms",
            "extra": "category=workflow, cv=31.6%, noisy=true"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 10.407405850000506,
            "unit": "ms",
            "extra": "category=workflow, cv=1.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.5251057786666207,
            "unit": "ms",
            "extra": "category=workflow, cv=6.1%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "f6cbb4a577d45fd8afe00ef6f3e5e44bcbd74b80",
          "message": "chore: ratchet test262 baseline after PRs #479-#481 (#482)\n\nnon-strict: 27674 → 27686 (+12)\nstrict:     25911 → 25923 (+12)\n\nCovers gains from:\n- PR #479: SuperCall rest-param/defaults + derived-this TDZ + eval_super_dispatch\n- PR #480: iterator close on abrupt generator resume in dstr\n- PR #481: §10.2.11 TDZ pre-pass for class constructor param binding\n\nCo-authored-by: Claude Sonnet 4.6 <noreply@anthropic.com>",
          "timestamp": "2026-06-27T14:25:43Z",
          "url": "https://github.com/dowdiness/js_engine/commit/f6cbb4a577d45fd8afe00ef6f3e5e44bcbd74b80"
        },
        "date": 1782627939825,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.2893613864,
            "unit": "ms",
            "extra": "category=regression, cv=10.7%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03503440440000041,
            "unit": "ms",
            "extra": "category=regression, cv=26.2%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.3028574352000014,
            "unit": "ms",
            "extra": "category=regression, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 14317.130767400002,
            "unit": "ms",
            "extra": "category=regression, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 16.631985249996433,
            "unit": "ms",
            "extra": "category=regression, cv=6.9%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0019948603620000642,
            "unit": "ms",
            "extra": "category=component, cv=2.1%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.2015209319999267,
            "unit": "ms",
            "extra": "category=component, cv=13.1%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0006131243320000357,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00017984681600001062,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.00002693486305999977,
            "unit": "ms",
            "extra": "category=component, cv=1.7%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 21.620783099997787,
            "unit": "ms",
            "extra": "category=component, cv=16.8%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 31.87077309999999,
            "unit": "ms",
            "extra": "category=component, cv=6.3%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 30.57168836666679,
            "unit": "ms",
            "extra": "category=component, cv=8.9%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 14.962228816667386,
            "unit": "ms",
            "extra": "category=component, cv=7.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 23.30144855555587,
            "unit": "ms",
            "extra": "category=component, cv=3.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 39.69642177777715,
            "unit": "ms",
            "extra": "category=component, cv=3.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 40.228504355557696,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 38.69843091111139,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 7.554276800001712,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 11.448460466666278,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 44.72406617777759,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 42.497640488891115,
            "unit": "ms",
            "extra": "category=component, cv=2.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 8.722051533331655,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 13.671022466666503,
            "unit": "ms",
            "extra": "category=component, cv=1.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 15.752419599999364,
            "unit": "ms",
            "extra": "category=component, cv=2.9%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 6.529010450000352,
            "unit": "ms",
            "extra": "category=component, cv=5.1%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1054.2869795000006,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 7.553015766666794,
            "unit": "ms",
            "extra": "category=component, cv=8.1%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.080291900000593,
            "unit": "ms",
            "extra": "category=component, cv=22.1%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.030475314000002498,
            "unit": "ms",
            "extra": "category=workflow, cv=0.6%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.02803036042500171,
            "unit": "ms",
            "extra": "category=workflow, cv=3.2%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 28.68166420000198,
            "unit": "ms",
            "extra": "category=workflow, cv=8.6%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 27.205402900000344,
            "unit": "ms",
            "extra": "category=workflow, cv=4.6%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.022835203166658175,
            "unit": "ms",
            "extra": "category=workflow, cv=30.4%, noisy=true"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 10.154311319999978,
            "unit": "ms",
            "extra": "category=workflow, cv=5.5%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.5249414786665972,
            "unit": "ms",
            "extra": "category=workflow, cv=6.6%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "be7091a471303c4a6c6bb213f382f89d3802d45b",
          "message": "feat(engine): characterize lookup pending jobs (#581)",
          "timestamp": "2026-07-26T05:36:57Z",
          "url": "https://github.com/dowdiness/js_engine/commit/be7091a471303c4a6c6bb213f382f89d3802d45b"
        },
        "date": 1785044302084,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.2885829423999997,
            "unit": "ms",
            "extra": "category=regression, cv=7.4%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.033430838299999766,
            "unit": "ms",
            "extra": "category=regression, cv=27.2%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.28677857519999894,
            "unit": "ms",
            "extra": "category=regression, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 13805.659816399997,
            "unit": "ms",
            "extra": "category=regression, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 13.014065124998524,
            "unit": "ms",
            "extra": "category=regression, cv=12.0%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.00189019934599995,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.1876031380000058,
            "unit": "ms",
            "extra": "category=component, cv=12.0%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0005605846690000034,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00019294037000001989,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.00002769659114000096,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 19.474030099998345,
            "unit": "ms",
            "extra": "category=component, cv=14.6%, noisy=false"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 29.54734404999932,
            "unit": "ms",
            "extra": "category=component, cv=7.0%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 29.124394566666403,
            "unit": "ms",
            "extra": "category=component, cv=13.2%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 12.903519816665598,
            "unit": "ms",
            "extra": "category=component, cv=7.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 23.35220284444545,
            "unit": "ms",
            "extra": "category=component, cv=2.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 37.18645311111113,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 37.8513766444437,
            "unit": "ms",
            "extra": "category=component, cv=2.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 37.530560400000674,
            "unit": "ms",
            "extra": "category=component, cv=2.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 7.481840066666741,
            "unit": "ms",
            "extra": "category=component, cv=3.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 10.800710777779264,
            "unit": "ms",
            "extra": "category=component, cv=3.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 44.827467133333094,
            "unit": "ms",
            "extra": "category=component, cv=4.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 38.051021577776154,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 8.373529044443018,
            "unit": "ms",
            "extra": "category=component, cv=4.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 13.33570991111208,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 15.006737422222635,
            "unit": "ms",
            "extra": "category=component, cv=1.8%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 5.747676866666976,
            "unit": "ms",
            "extra": "category=component, cv=7.6%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 813.2337351250062,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 6.788758533333507,
            "unit": "ms",
            "extra": "category=component, cv=10.4%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 1.9437710600002902,
            "unit": "ms",
            "extra": "category=component, cv=19.9%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.02813075673333176,
            "unit": "ms",
            "extra": "category=workflow, cv=0.5%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.024804279324999512,
            "unit": "ms",
            "extra": "category=workflow, cv=3.3%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 26.183871599996927,
            "unit": "ms",
            "extra": "category=workflow, cv=9.7%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 25.620299800000787,
            "unit": "ms",
            "extra": "category=workflow, cv=5.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.01959296850000586,
            "unit": "ms",
            "extra": "category=workflow, cv=34.6%, noisy=true"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 8.267920490000398,
            "unit": "ms",
            "extra": "category=workflow, cv=2.0%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.486093122666663,
            "unit": "ms",
            "extra": "category=workflow, cv=4.4%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "7cc9041124828ecdc47bd9ccbf935d1a8475cecc",
          "message": "Merge pull request #776 from dowdiness/codex/issue-742\n\nfeat(bytecode): suspend plain member preparation",
          "timestamp": "2026-08-02T05:15:34Z",
          "url": "https://github.com/dowdiness/js_engine/commit/7cc9041124828ecdc47bd9ccbf935d1a8475cecc"
        },
        "date": 1785648963036,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.2537136591999998,
            "unit": "ms",
            "extra": "category=regression, cv=10.2%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.033881147399999506,
            "unit": "ms",
            "extra": "category=regression, cv=29.6%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.3074529995999997,
            "unit": "ms",
            "extra": "category=regression, cv=2.6%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 15644.736901999999,
            "unit": "ms",
            "extra": "category=regression, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 19.063698249998197,
            "unit": "ms",
            "extra": "category=regression, cv=5.1%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.001855948669999867,
            "unit": "ms",
            "extra": "category=component, cv=2.8%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.1853834120000244,
            "unit": "ms",
            "extra": "category=component, cv=14.5%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0010242696140000482,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.0002081480399999534,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000026330208919998838,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 20.993019699997966,
            "unit": "ms",
            "extra": "category=component, cv=18.9%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 32.611443683334805,
            "unit": "ms",
            "extra": "category=component, cv=7.7%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 30.445152516665985,
            "unit": "ms",
            "extra": "category=component, cv=8.5%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 17.762755116665602,
            "unit": "ms",
            "extra": "category=component, cv=6.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 22.42985686666604,
            "unit": "ms",
            "extra": "category=component, cv=2.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 34.07373862222303,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 34.108032866666974,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 36.009499311112776,
            "unit": "ms",
            "extra": "category=component, cv=1.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 16.704139644443703,
            "unit": "ms",
            "extra": "category=component, cv=3.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 22.45661895555612,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 53.36643124444333,
            "unit": "ms",
            "extra": "category=component, cv=1.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 39.218362088889506,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 18.82546728888798,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 15.050338511110747,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 14.514325999999548,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 6.36856898333208,
            "unit": "ms",
            "extra": "category=component, cv=8.2%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1208.9120058750013,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 7.765336483332793,
            "unit": "ms",
            "extra": "category=component, cv=4.0%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 1.964803579999425,
            "unit": "ms",
            "extra": "category=component, cv=23.4%, noisy=true"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 6.200958149996586,
            "unit": "ms",
            "extra": "category=component, cv=15.2%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.0300025483333331,
            "unit": "ms",
            "extra": "category=workflow, cv=1.0%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.026189702550000943,
            "unit": "ms",
            "extra": "category=workflow, cv=4.0%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 29.090984999999637,
            "unit": "ms",
            "extra": "category=workflow, cv=10.2%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 25.33334269000072,
            "unit": "ms",
            "extra": "category=workflow, cv=5.2%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.020913387499992185,
            "unit": "ms",
            "extra": "category=workflow, cv=32.3%, noisy=true"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 12.81551852000033,
            "unit": "ms",
            "extra": "category=workflow, cv=8.1%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.5071323733334043,
            "unit": "ms",
            "extra": "category=workflow, cv=7.3%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "7e3f746dba8a1c432fc3d49e7ba0544aa2bc2607",
          "message": "feat(runtime): admit static own-data member calls (#848)",
          "timestamp": "2026-08-09T03:05:09Z",
          "url": "https://github.com/dowdiness/js_engine/commit/7e3f746dba8a1c432fc3d49e7ba0544aa2bc2607"
        },
        "date": 1786247415148,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.334236684800001,
            "unit": "ms",
            "extra": "category=regression, cv=5.1%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03526684250000016,
            "unit": "ms",
            "extra": "category=regression, cv=29.3%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.2965547552000004,
            "unit": "ms",
            "extra": "category=regression, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 16940.5926482,
            "unit": "ms",
            "extra": "category=regression, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 20.358452375003253,
            "unit": "ms",
            "extra": "category=regression, cv=2.9%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0019882891780001223,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.215746881999774,
            "unit": "ms",
            "extra": "category=component, cv=13.0%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0010324144889999006,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.0002075777707999921,
            "unit": "ms",
            "extra": "category=component, cv=2.1%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000028219936540001653,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 23.460969599997043,
            "unit": "ms",
            "extra": "category=component, cv=15.1%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 37.9467209999988,
            "unit": "ms",
            "extra": "category=component, cv=6.5%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 33.53353904999919,
            "unit": "ms",
            "extra": "category=component, cv=7.4%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 23.70467871666721,
            "unit": "ms",
            "extra": "category=component, cv=5.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 177.75965993333313,
            "unit": "ms",
            "extra": "category=component, cv=0.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 126.26347882222099,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 127.0770022222216,
            "unit": "ms",
            "extra": "category=component, cv=1.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 128.08600015555663,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 33.62749600000033,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 41.70526822222164,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 152.8354638666678,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 128.62100846666596,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 36.51177124444511,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 30.914758977777737,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 33.20844435555628,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 7.93778626666608,
            "unit": "ms",
            "extra": "category=component, cv=7.6%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1297.0739065000053,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 9.381164033333578,
            "unit": "ms",
            "extra": "category=component, cv=9.1%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.176524100000679,
            "unit": "ms",
            "extra": "category=component, cv=15.2%, noisy=true"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 7.376903999999922,
            "unit": "ms",
            "extra": "category=component, cv=16.9%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.03160772253333514,
            "unit": "ms",
            "extra": "category=workflow, cv=0.9%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.026528114900000226,
            "unit": "ms",
            "extra": "category=workflow, cv=4.3%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 34.48952219999919,
            "unit": "ms",
            "extra": "category=workflow, cv=4.1%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 31.27572997000098,
            "unit": "ms",
            "extra": "category=workflow, cv=5.3%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.047879870166662536,
            "unit": "ms",
            "extra": "category=workflow, cv=11.0%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 20.351547810001357,
            "unit": "ms",
            "extra": "category=workflow, cv=4.2%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.5260573906667027,
            "unit": "ms",
            "extra": "category=workflow, cv=8.9%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "8ddc16b02880becdaa8ec33590563b52a781957d",
          "message": "feat(bytecode): resume coercing addition through runtime (#914)\n\n* compiler: retain binary expression origin\n\n* runtime: add resumable coercing addition\n\n* compiler: admit plain addition suspension\n\n* tests: prove coercing addition parity\n\n* tests: close coercing addition evidence matrix\n\n* runtime: restore Array addition coercion parity\n\n* runtime: complete primitive addition synchronously\n\n* tests: validate primitive addition fast path\n\n* tests: isolate candidate addition fast-path benchmark\n\n* tests: remove retired candidate benchmark interface",
          "timestamp": "2026-08-16T00:31:21Z",
          "url": "https://github.com/dowdiness/js_engine/commit/8ddc16b02880becdaa8ec33590563b52a781957d"
        },
        "date": 1786849624525,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.2881979667999979,
            "unit": "ms",
            "extra": "category=regression, cv=6.6%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.033835506899999916,
            "unit": "ms",
            "extra": "category=regression, cv=29.4%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.3044421848000002,
            "unit": "ms",
            "extra": "category=regression, cv=9.6%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 16866.462178799997,
            "unit": "ms",
            "extra": "category=regression, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 24.393405875005556,
            "unit": "ms",
            "extra": "category=regression, cv=1.9%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0019104227739999763,
            "unit": "ms",
            "extra": "category=component, cv=8.9%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.208531848000071,
            "unit": "ms",
            "extra": "category=component, cv=8.2%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0012235737679998566,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00018726063320002287,
            "unit": "ms",
            "extra": "category=component, cv=4.1%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000027190513120000247,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 23.397448400000577,
            "unit": "ms",
            "extra": "category=component, cv=19.7%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 33.99508220000086,
            "unit": "ms",
            "extra": "category=component, cv=6.7%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 28.764409683332882,
            "unit": "ms",
            "extra": "category=component, cv=10.5%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 21.559300966665614,
            "unit": "ms",
            "extra": "category=component, cv=5.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 207.1508354666656,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 151.8342801777769,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 149.81681295555512,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 153.8256670888895,
            "unit": "ms",
            "extra": "category=component, cv=0.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 34.96907006666685,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 48.5677837333325,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 190.43188804444443,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 178.2226613111115,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 39.5207595777769,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 34.78887177777878,
            "unit": "ms",
            "extra": "category=component, cv=0.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 35.82037815555684,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 7.327360149998761,
            "unit": "ms",
            "extra": "category=component, cv=10.5%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1602.2587964999948,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 8.993968099999865,
            "unit": "ms",
            "extra": "category=component, cv=6.2%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.0639982199997755,
            "unit": "ms",
            "extra": "category=component, cv=18.3%, noisy=true"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 6.14736940000148,
            "unit": "ms",
            "extra": "category=component, cv=11.1%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.031371537533328706,
            "unit": "ms",
            "extra": "category=workflow, cv=1.4%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.026474187012499532,
            "unit": "ms",
            "extra": "category=workflow, cv=7.2%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 30.245469299994873,
            "unit": "ms",
            "extra": "category=workflow, cv=9.5%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 25.801725880000156,
            "unit": "ms",
            "extra": "category=workflow, cv=5.5%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.17198996933331848,
            "unit": "ms",
            "extra": "category=workflow, cv=11.0%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 17.966639689999575,
            "unit": "ms",
            "extra": "category=workflow, cv=5.0%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.5072060020000402,
            "unit": "ms",
            "extra": "category=workflow, cv=7.5%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "f9ffe7ab4a49c7655138df89798de788fb7c65e7",
          "message": "fix(guardrails): observe lastIndexOf search progress (#954)",
          "timestamp": "2026-08-23T00:58:01Z",
          "url": "https://github.com/dowdiness/js_engine/commit/f9ffe7ab4a49c7655138df89798de788fb7c65e7"
        },
        "date": 1787454584299,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.2396189400000004,
            "unit": "ms",
            "extra": "category=regression, cv=5.2%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03382406829999971,
            "unit": "ms",
            "extra": "category=regression, cv=24.9%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.2982775079999992,
            "unit": "ms",
            "extra": "category=regression, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 17445.770881999997,
            "unit": "ms",
            "extra": "category=regression, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 23.31624600000214,
            "unit": "ms",
            "extra": "category=regression, cv=8.7%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.001852652314000123,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.213005943999975,
            "unit": "ms",
            "extra": "category=component, cv=18.7%, noisy=true"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.001175331576999946,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.0002029695588000002,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000026031681539997803,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 23.36561380000203,
            "unit": "ms",
            "extra": "category=component, cv=21.7%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 33.71956158333536,
            "unit": "ms",
            "extra": "category=component, cv=5.9%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 29.429104566665774,
            "unit": "ms",
            "extra": "category=component, cv=9.0%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 21.621942216668682,
            "unit": "ms",
            "extra": "category=component, cv=6.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 186.76523868888938,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 140.42615646666704,
            "unit": "ms",
            "extra": "category=component, cv=3.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 139.08997773333166,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 141.5564586000006,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 32.982271711109206,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 46.17921017777731,
            "unit": "ms",
            "extra": "category=component, cv=2.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 179.57352535555518,
            "unit": "ms",
            "extra": "category=component, cv=0.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 163.22788086666648,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 36.83785644444223,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 33.373379022221904,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 33.11498828888871,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 7.380660566666727,
            "unit": "ms",
            "extra": "category=component, cv=17.5%, noisy=true"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1566.0643111249992,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 7.993969066666128,
            "unit": "ms",
            "extra": "category=component, cv=2.8%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.5047064400004455,
            "unit": "ms",
            "extra": "category=component, cv=12.3%, noisy=false"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 6.323057800001697,
            "unit": "ms",
            "extra": "category=component, cv=18.7%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.031057893466673946,
            "unit": "ms",
            "extra": "category=workflow, cv=1.3%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.02612942682499888,
            "unit": "ms",
            "extra": "category=workflow, cv=3.7%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 30.314408200001346,
            "unit": "ms",
            "extra": "category=workflow, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 26.250353759999268,
            "unit": "ms",
            "extra": "category=workflow, cv=5.3%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.17093720083334002,
            "unit": "ms",
            "extra": "category=workflow, cv=12.1%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 17.69530182999937,
            "unit": "ms",
            "extra": "category=workflow, cv=5.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.49528170733334265,
            "unit": "ms",
            "extra": "category=workflow, cv=3.6%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "f9620f39b4350af2f13c50f625024ace3f78f4cd",
          "message": "docs: define cross-engine reference measurements (#1006)\n\n* docs: define cross-engine reference measurements\n\n* docs: clarify cross-engine measurement status\n\n* docs: distinguish candidate probe evidence",
          "timestamp": "2026-08-30T04:33:42Z",
          "url": "https://github.com/dowdiness/js_engine/commit/f9620f39b4350af2f13c50f625024ace3f78f4cd"
        },
        "date": 1788077239675,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.4685098580000002,
            "unit": "ms",
            "extra": "category=regression, cv=8.5%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03497637879999993,
            "unit": "ms",
            "extra": "category=regression, cv=49.0%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.3019206388,
            "unit": "ms",
            "extra": "category=regression, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 16028.658927799997,
            "unit": "ms",
            "extra": "category=regression, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 19.59439525000198,
            "unit": "ms",
            "extra": "category=regression, cv=11.8%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0018726688640002978,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.3301755099999715,
            "unit": "ms",
            "extra": "category=component, cv=7.7%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0010168607919999345,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00018543403799996014,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.00002643131057999855,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 22.183472600000094,
            "unit": "ms",
            "extra": "category=component, cv=21.0%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 32.37791434999915,
            "unit": "ms",
            "extra": "category=component, cv=6.5%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 29.947810650000854,
            "unit": "ms",
            "extra": "category=component, cv=11.6%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 21.398320533333756,
            "unit": "ms",
            "extra": "category=component, cv=5.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 81.01231671111181,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 75.88377297777721,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 76.75851879999973,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 76.04327506666692,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/call_frame",
            "value": 25.848156622222934,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 37.07546340000116,
            "unit": "ms",
            "extra": "category=component, cv=1.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 112.47728768889081,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 101.32452482222128,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 29.187830022222546,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 23.43470915555631,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 21.948587777777963,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 6.156934683332414,
            "unit": "ms",
            "extra": "category=component, cv=8.9%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1284.1030617500037,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 7.1889154999992275,
            "unit": "ms",
            "extra": "category=component, cv=6.4%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.585847089998715,
            "unit": "ms",
            "extra": "category=component, cv=24.4%, noisy=true"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 6.330751700000837,
            "unit": "ms",
            "extra": "category=component, cv=11.3%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.031045050200006998,
            "unit": "ms",
            "extra": "category=workflow, cv=0.6%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.026040799762499227,
            "unit": "ms",
            "extra": "category=workflow, cv=3.0%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 28.63736730000528,
            "unit": "ms",
            "extra": "category=workflow, cv=2.2%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 25.97508458999975,
            "unit": "ms",
            "extra": "category=workflow, cv=5.5%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.17480283216667886,
            "unit": "ms",
            "extra": "category=workflow, cv=11.9%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 16.423583680000448,
            "unit": "ms",
            "extra": "category=workflow, cv=6.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.49490170999998623,
            "unit": "ms",
            "extra": "category=workflow, cv=7.0%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "f7788709e0c1c2dc227fdbb743462dd85c17bf79",
          "message": "fix: localize named-function fallback for Diago bytecode execution (#1025)\n\n* test: add candidate Diago readiness matrix\n\nShare pinned assets and six stable-facade tests between explicit Tree-walker\nand candidate configurations. Record all eight candidate target/profile\ncells passing, with a JS debug Tree-walker comparison and raw output.\n\n* test: profile Diago candidate routes and fallback boundaries\n\nMeasure static candidate plans and actual lifecycle/body entries while\nretaining the six unchanged stable-facade readiness assertions. Record\nwhole-program Tree-walker routing in the MathJax and Rough.js bundles and\npropose a bounded named-function-expression fallback follow-up.\n\nKeep instrumentation in a temporary generated JS copy, add fail-closed\nobserver tests, and classify only the new test-package imports.\n\nValidation: six observer tests, the projection bridge test, six instrumented\nreadiness tests, strict JS checks, interface/format checks, and architecture\nboundary audit. The production engine and pinned inputs are unchanged.\n\n* fix: localize candidate fallback for named function expressions\n\nNamed expressions forced the entire source onto plain tree execution even\nwhen eligible siblings and descendants had verified bytecode plans. Keep\nthe existing named-expression tree selection and runtime self-name binding,\nbut allow the candidate materializer to retain the surrounding plan.\n\nCover actual sibling and descendant routes, recursion, shadowing, escaped\nclosures, later evals, Promise callbacks, source identity and source text.\nKeep the excluded async and generator families on the plain tree route.\n\nValidation: strict JS check; 4,370 JS tests; interface generation and format.\nThe instrumented Diago oracle passed all six unchanged tests; the complete\ntarget/profile matrix is recorded separately after completion.\n\n* docs: record Diago readiness after local named fallback\n\nRecord all eight candidate target/profile cells passing the unchanged six\nassertions for implementation 2c91271e. Preserve the final source-attributed\nroute diagnostic and architecture audit output alongside the earlier evidence.\n\nMathJax contributes 101,472 bytecode starts across five cases and Rough.js\ncontributes 210; neither bundle enters the plain-tree whole-program path.\nThese are execution-route counts, not performance measurements.\n\n* test: express named fallback expectations by function and behavior\n\nMatch observed routes to function source coordinates instead of activation\npositions and complete executor sequences. Keep recorder ownership and the\nwhole-program async/generator exclusions explicit.\n\nName the self-binding cases and expose their names on failure. Express the\nEngine assertions as named JSON fields and compare source text against the\ninput fixture instead of duplicating a long escaped snapshot.\n\nValidation: restoring the old named-expression guard temporarily made three\nroute regressions fail; the guard was then restored to the fixed version.\nAll 4,370 JS tests and strict JS checking pass. Production code is unchanged.\n\n* refactor: keep Diago readiness tooling minimal\n\nMake validates the explicit target, profile and executor, then runs one\nstrict moon test command within the existing 900-second bound. Preserve\nboth build-time policies using the shared original fixture files.\n\nRemove the one-off generated-JS profiler, its helper tests, the profile\npackage and its import rules. Keep the recorded measurements and raw logs\nin an archive with links to the historical diagnostic implementation.\nRewrite the README around the maintained tests and recorded results.\n\nValidation: both JS debug readiness policies pass 6/6; 16 command dispatch\ncombinations, defaults, invalid inputs and failure propagation checked;\nmoon test --deny-warn verified to reject a compilation warning. Boundary\naudit, strict checks, interfaces, formatting, links and evidence hashes pass.\nEngine code and original fixtures are unchanged.\n\n* fix: preserve semantics across mixed candidate execution boundaries\n\nLocal named-expression fallback exposed five latent runtime defects in\nthe Test262 harness and its callbacks. Treat arrow normal completion as\nundefined, retain materializers during native constructor execution, and\nclear the enclosing materializer when entering a separately parsed script.\nRoute typed-array constant string indices through integer-indexed access\nand resolve immutable global bindings as global references in managed code.\n\nAdd five minimal candidate regressions, each observed failing before its\nfix. All CI regressions now pass locally: strict 29/29 executed and\ndiscovered, non-strict 33/33 executed and discovered, no skips. The JS\nsuite passes 4384/4384 and candidate Diago JS debug passes 6/6. Strict\nchecking, boundary audit, interfaces and formatting pass. No skip list,\nbaseline, public interface or original Diago fixture changes.\n\n* fix: distinguish lexical bindings from readonly global properties\n\nApply global-object descriptor semantics only to VarBinding cells in the\nroot environment. A lexical binding can shadow a configurable readonly\nproperty and must retain its own mutable cell. Keep synchronous and managed\nreference resolution aligned.\n\nThe focused shadowing regression failed before the fix. All six boundary\nregressions and the JS suite (4385/4385) now pass. The CI regression subset\npasses in the authoritative runner: strict 29/29 executed and discovered,\nnon-strict 33/33 executed and discovered, no skips. One concurrent local\nrunner invocation aborted without a results artifact; a serial invocation\nafter the build/test processes completed passed. Strict checking, interface\ngeneration, formatting and the architecture boundary audit also pass.",
          "timestamp": "2026-09-06T04:16:31Z",
          "url": "https://github.com/dowdiness/js_engine/commit/f7788709e0c1c2dc227fdbb743462dd85c17bf79"
        },
        "date": 1788678142925,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.2480492056,
            "unit": "ms",
            "extra": "category=regression, cv=6.8%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.033619338600000014,
            "unit": "ms",
            "extra": "category=regression, cv=28.3%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.2916162440000023,
            "unit": "ms",
            "extra": "category=regression, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 15746.053637399997,
            "unit": "ms",
            "extra": "category=regression, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 18.102885250002146,
            "unit": "ms",
            "extra": "category=regression, cv=6.0%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0019225580480001516,
            "unit": "ms",
            "extra": "category=component, cv=10.5%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.178591037999955,
            "unit": "ms",
            "extra": "category=component, cv=14.4%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0010086396570001086,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.0001873307803999749,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.00002609100031999929,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 22.739961900003255,
            "unit": "ms",
            "extra": "category=component, cv=21.0%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 32.296870766666444,
            "unit": "ms",
            "extra": "category=component, cv=7.0%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 29.257036133332683,
            "unit": "ms",
            "extra": "category=component, cv=9.2%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 20.197552083332262,
            "unit": "ms",
            "extra": "category=component, cv=10.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 73.03178757777786,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 70.52775911110933,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 70.55931379999966,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 69.53890868889219,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 27.02969175555562,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 82.94965973333261,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 30.54798357777698,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 107.74128804444335,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 99.3950514666678,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 21.840372066666735,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 21.408773711109017,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 18.71742911111085,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 5.979178500001339,
            "unit": "ms",
            "extra": "category=component, cv=11.6%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1149.530917250002,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 7.132220549999813,
            "unit": "ms",
            "extra": "category=component, cv=5.9%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.353485520000686,
            "unit": "ms",
            "extra": "category=component, cv=12.0%, noisy=false"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 6.232785349998449,
            "unit": "ms",
            "extra": "category=component, cv=16.0%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.030578497066672816,
            "unit": "ms",
            "extra": "category=workflow, cv=0.4%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.026044872412499538,
            "unit": "ms",
            "extra": "category=workflow, cv=3.1%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 29.977681299994583,
            "unit": "ms",
            "extra": "category=workflow, cv=15.7%, noisy=true"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 25.696289329999416,
            "unit": "ms",
            "extra": "category=workflow, cv=5.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.17394334816665405,
            "unit": "ms",
            "extra": "category=workflow, cv=12.7%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 15.123386759999558,
            "unit": "ms",
            "extra": "category=workflow, cv=6.8%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.501017330666616,
            "unit": "ms",
            "extra": "category=workflow, cv=4.0%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "7edb4e685535e165c284512c06564f9477931136",
          "message": "test: consolidate redundant invariant coverage (#1043)",
          "timestamp": "2026-09-12T02:52:40Z",
          "url": "https://github.com/dowdiness/js_engine/commit/7edb4e685535e165c284512c06564f9477931136"
        },
        "date": 1789284142016,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.3717195271999998,
            "unit": "ms",
            "extra": "category=regression, cv=5.3%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.036161261600000126,
            "unit": "ms",
            "extra": "category=regression, cv=33.7%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.31026057760000003,
            "unit": "ms",
            "extra": "category=regression, cv=9.0%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 15887.851110599999,
            "unit": "ms",
            "extra": "category=regression, cv=2.7%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 18.747999874995003,
            "unit": "ms",
            "extra": "category=regression, cv=18.1%, noisy=true"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0018367586239998925,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.2856629659997416,
            "unit": "ms",
            "extra": "category=component, cv=14.4%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0010282045980001563,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00019134640480000526,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.00002633392292000005,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 22.843802400003188,
            "unit": "ms",
            "extra": "category=component, cv=23.2%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 34.55720788333322,
            "unit": "ms",
            "extra": "category=component, cv=5.6%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 31.500391133334297,
            "unit": "ms",
            "extra": "category=component, cv=11.0%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 22.176623549999203,
            "unit": "ms",
            "extra": "category=component, cv=5.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 72.9437577777788,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 70.95974155555595,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 71.66264111111134,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 73.9874734888875,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 29.35138188888862,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 88.06028942222021,
            "unit": "ms",
            "extra": "category=component, cv=2.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 30.018777555555836,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 111.71134571111244,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 99.46221451111033,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 21.49220522222329,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 21.870329955554595,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 18.806979711111246,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 6.391839983333194,
            "unit": "ms",
            "extra": "category=component, cv=10.4%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1114.1388005000044,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 7.292593666667139,
            "unit": "ms",
            "extra": "category=component, cv=3.2%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.48803426999948,
            "unit": "ms",
            "extra": "category=component, cv=14.6%, noisy=false"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 6.880198199996085,
            "unit": "ms",
            "extra": "category=component, cv=15.7%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.031551936600002224,
            "unit": "ms",
            "extra": "category=workflow, cv=16.6%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.026779157412500705,
            "unit": "ms",
            "extra": "category=workflow, cv=4.3%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 31.48804029999883,
            "unit": "ms",
            "extra": "category=workflow, cv=15.6%, noisy=true"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 27.487809290000882,
            "unit": "ms",
            "extra": "category=workflow, cv=5.9%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.19538725766665202,
            "unit": "ms",
            "extra": "category=workflow, cv=11.0%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 16.823461159999134,
            "unit": "ms",
            "extra": "category=workflow, cv=6.6%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.505290053333408,
            "unit": "ms",
            "extra": "category=workflow, cv=5.0%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "7edb4e685535e165c284512c06564f9477931136",
          "message": "test: consolidate redundant invariant coverage (#1043)",
          "timestamp": "2026-09-12T02:52:40Z",
          "url": "https://github.com/dowdiness/js_engine/commit/7edb4e685535e165c284512c06564f9477931136"
        },
        "date": 1789889909649,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.3895575655999999,
            "unit": "ms",
            "extra": "category=regression, cv=6.0%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03680620560000016,
            "unit": "ms",
            "extra": "category=regression, cv=27.1%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.30441733479999744,
            "unit": "ms",
            "extra": "category=regression, cv=5.2%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 15652.016308799997,
            "unit": "ms",
            "extra": "category=regression, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 18.405070874994635,
            "unit": "ms",
            "extra": "category=regression, cv=12.4%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0018996679300002284,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.3321566239999953,
            "unit": "ms",
            "extra": "category=component, cv=10.1%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0010180743869998552,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00018253772359994472,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000026032199600003085,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 21.72909519999812,
            "unit": "ms",
            "extra": "category=component, cv=21.5%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 31.788187699999735,
            "unit": "ms",
            "extra": "category=component, cv=6.4%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 31.030510666665702,
            "unit": "ms",
            "extra": "category=component, cv=9.0%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 21.961476200002167,
            "unit": "ms",
            "extra": "category=component, cv=4.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 72.44528671111135,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 69.61207708888945,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 70.08634266666614,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 70.66708195555451,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 27.42407357777896,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 81.23104135555462,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 29.172045111111625,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 107.4684386888907,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 95.78840737777709,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 21.527711844446216,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 21.98114826666683,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 18.630933533333398,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 6.176828816665996,
            "unit": "ms",
            "extra": "category=component, cv=11.5%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1153.1004611249991,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 7.364841416667332,
            "unit": "ms",
            "extra": "category=component, cv=5.8%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.4939223300002054,
            "unit": "ms",
            "extra": "category=component, cv=11.7%, noisy=false"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 6.636447950002912,
            "unit": "ms",
            "extra": "category=component, cv=18.0%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.030693255266663614,
            "unit": "ms",
            "extra": "category=workflow, cv=0.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.02665400219999974,
            "unit": "ms",
            "extra": "category=workflow, cv=3.5%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 28.2691087000072,
            "unit": "ms",
            "extra": "category=workflow, cv=3.0%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 26.25673420000036,
            "unit": "ms",
            "extra": "category=workflow, cv=5.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.1868659816666574,
            "unit": "ms",
            "extra": "category=workflow, cv=11.5%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 15.139076329999082,
            "unit": "ms",
            "extra": "category=workflow, cv=6.5%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.5021530713332663,
            "unit": "ms",
            "extra": "category=workflow, cv=6.8%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "7edb4e685535e165c284512c06564f9477931136",
          "message": "test: consolidate redundant invariant coverage (#1043)",
          "timestamp": "2026-09-12T02:52:40Z",
          "url": "https://github.com/dowdiness/js_engine/commit/7edb4e685535e165c284512c06564f9477931136"
        },
        "date": 1790495547480,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.4424468256,
            "unit": "ms",
            "extra": "category=regression, cv=5.1%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03478960200000012,
            "unit": "ms",
            "extra": "category=regression, cv=29.4%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.30704528879999954,
            "unit": "ms",
            "extra": "category=regression, cv=3.9%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 15871.833568599997,
            "unit": "ms",
            "extra": "category=regression, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 19.388287125002535,
            "unit": "ms",
            "extra": "category=regression, cv=7.2%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0019361430300000356,
            "unit": "ms",
            "extra": "category=component, cv=1.5%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.376605166000256,
            "unit": "ms",
            "extra": "category=component, cv=8.1%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0010666480889999364,
            "unit": "ms",
            "extra": "category=component, cv=2.0%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00021830228080004454,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000026669014600001975,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 23.170933099996184,
            "unit": "ms",
            "extra": "category=component, cv=19.9%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 34.543767699997986,
            "unit": "ms",
            "extra": "category=component, cv=6.4%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 31.60685429999964,
            "unit": "ms",
            "extra": "category=component, cv=12.0%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 21.92833225000019,
            "unit": "ms",
            "extra": "category=component, cv=5.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 73.66248926666513,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 72.00332848889002,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 71.87188080000084,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 73.1593477777781,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 28.49992508889085,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 84.42354897777872,
            "unit": "ms",
            "extra": "category=component, cv=3.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 30.48709246666533,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 113.33626346666716,
            "unit": "ms",
            "extra": "category=component, cv=1.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 101.22076302222236,
            "unit": "ms",
            "extra": "category=component, cv=2.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 22.303209022223022,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 22.41890515555537,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 19.225150177777845,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 7.012707416667642,
            "unit": "ms",
            "extra": "category=component, cv=11.2%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1227.4303478750007,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 8.208731433333014,
            "unit": "ms",
            "extra": "category=component, cv=6.2%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.594587320000282,
            "unit": "ms",
            "extra": "category=component, cv=11.8%, noisy=false"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 7.586155349998444,
            "unit": "ms",
            "extra": "category=component, cv=22.2%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.03179623133333322,
            "unit": "ms",
            "extra": "category=workflow, cv=3.6%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.02758909288750002,
            "unit": "ms",
            "extra": "category=workflow, cv=3.7%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 33.00897610000393,
            "unit": "ms",
            "extra": "category=workflow, cv=15.4%, noisy=true"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 28.76320431999979,
            "unit": "ms",
            "extra": "category=workflow, cv=5.5%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.19827023683332665,
            "unit": "ms",
            "extra": "category=workflow, cv=11.6%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 17.218297129999556,
            "unit": "ms",
            "extra": "category=workflow, cv=6.0%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.5267256259999511,
            "unit": "ms",
            "extra": "category=workflow, cv=6.3%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "7bcb4d1747e88e43cb5bee78205b7c9473a3a2a5",
          "message": "fix(generator): preserve sync yield* iterator results (#1083)\n\n* fix(generator): preserve sync delegated iterator results\n\n* Clarify delegated generator result carrier comments",
          "timestamp": "2026-10-04T07:15:35Z",
          "url": "https://github.com/dowdiness/js_engine/commit/7bcb4d1747e88e43cb5bee78205b7c9473a3a2a5"
        },
        "date": 1791100813464,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.3401311248000007,
            "unit": "ms",
            "extra": "category=regression, cv=6.0%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03164790309999933,
            "unit": "ms",
            "extra": "category=regression, cv=32.2%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.2789516712000023,
            "unit": "ms",
            "extra": "category=regression, cv=2.7%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 16555.941991200005,
            "unit": "ms",
            "extra": "category=regression, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 19.249358375000156,
            "unit": "ms",
            "extra": "category=regression, cv=14.0%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0018302631559998842,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.2665448960000067,
            "unit": "ms",
            "extra": "category=component, cv=6.1%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.001057295178999979,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.0002005620031999658,
            "unit": "ms",
            "extra": "category=component, cv=2.6%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000027626451159999123,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 22.541248600001563,
            "unit": "ms",
            "extra": "category=component, cv=17.7%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 33.497444699999086,
            "unit": "ms",
            "extra": "category=component, cv=6.7%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 30.5016210499986,
            "unit": "ms",
            "extra": "category=component, cv=11.4%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 20.9894186666667,
            "unit": "ms",
            "extra": "category=component, cv=7.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 73.32280182222279,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 73.53342553333559,
            "unit": "ms",
            "extra": "category=component, cv=1.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 72.57248946666625,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 75.46232788888801,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 28.48032075555659,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 87.9976405777768,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 31.250898111111017,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 105.95277315555657,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 92.27729395555474,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 22.90462326666715,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 22.35347559999791,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 18.975795866667376,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 6.723287599998001,
            "unit": "ms",
            "extra": "category=component, cv=9.4%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1176.4466261250018,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 7.48838921666611,
            "unit": "ms",
            "extra": "category=component, cv=3.0%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.4887178300000956,
            "unit": "ms",
            "extra": "category=component, cv=14.1%, noisy=false"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 6.488342499999272,
            "unit": "ms",
            "extra": "category=component, cv=15.0%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.02485436179999572,
            "unit": "ms",
            "extra": "category=workflow, cv=1.5%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.025389131912499585,
            "unit": "ms",
            "extra": "category=workflow, cv=4.2%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 30.741409599996405,
            "unit": "ms",
            "extra": "category=workflow, cv=16.8%, noisy=true"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 27.129827449999574,
            "unit": "ms",
            "extra": "category=workflow, cv=5.6%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.18649291333333531,
            "unit": "ms",
            "extra": "category=workflow, cv=13.5%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 16.148742479999786,
            "unit": "ms",
            "extra": "category=workflow, cv=7.2%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.48519748133341395,
            "unit": "ms",
            "extra": "category=workflow, cv=5.8%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "e9b1fcacb087f9d7cd2252e33249ec2a5ecffdc9",
          "message": "fix(runtime): validate AsyncFromSync next results before property access (#1090)\n\n* fix(runtime): validate AsyncFromSync next result before properties\n\n* test: verify AsyncFromSync break closes original iterator",
          "timestamp": "2026-10-04T18:01:17Z",
          "url": "https://github.com/dowdiness/js_engine/commit/e9b1fcacb087f9d7cd2252e33249ec2a5ecffdc9"
        },
        "date": 1791707601721,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.3507206523999995,
            "unit": "ms",
            "extra": "category=regression, cv=5.3%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03174939580000008,
            "unit": "ms",
            "extra": "category=regression, cv=29.2%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.2792827671999996,
            "unit": "ms",
            "extra": "category=regression, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 15752.410651999997,
            "unit": "ms",
            "extra": "category=regression, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 18.208824249999452,
            "unit": "ms",
            "extra": "category=regression, cv=4.0%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0018425342859998924,
            "unit": "ms",
            "extra": "category=component, cv=2.4%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.3240859120000967,
            "unit": "ms",
            "extra": "category=component, cv=11.0%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0010581381690000413,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00018354824880000668,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000026636413979998326,
            "unit": "ms",
            "extra": "category=component, cv=2.6%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 22.625430999996023,
            "unit": "ms",
            "extra": "category=component, cv=20.8%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 35.58287859999885,
            "unit": "ms",
            "extra": "category=component, cv=5.3%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 32.13187779999863,
            "unit": "ms",
            "extra": "category=component, cv=11.6%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 22.504561533332648,
            "unit": "ms",
            "extra": "category=component, cv=8.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 75.37149877777878,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 72.98666044444481,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 72.10753417777855,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 71.2292976888899,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 28.108623177778725,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 85.21735824444396,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 30.135449622219635,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 110.16148982222334,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 97.52466993333525,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 22.939451777777865,
            "unit": "ms",
            "extra": "category=component, cv=2.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 22.4703934444438,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 19.174227466665126,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 6.810653950000415,
            "unit": "ms",
            "extra": "category=component, cv=14.7%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1189.728724749999,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 7.808459050000724,
            "unit": "ms",
            "extra": "category=component, cv=14.1%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.3826406300003877,
            "unit": "ms",
            "extra": "category=component, cv=13.7%, noisy=false"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 6.54740530000272,
            "unit": "ms",
            "extra": "category=component, cv=17.7%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.026115979466666862,
            "unit": "ms",
            "extra": "category=workflow, cv=1.3%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.027065902099999588,
            "unit": "ms",
            "extra": "category=workflow, cv=3.4%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 32.28605540000135,
            "unit": "ms",
            "extra": "category=workflow, cv=11.7%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 28.750129489999967,
            "unit": "ms",
            "extra": "category=workflow, cv=5.4%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.1924171539999904,
            "unit": "ms",
            "extra": "category=workflow, cv=12.3%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 16.608980520000042,
            "unit": "ms",
            "extra": "category=workflow, cv=5.8%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.5000173060000719,
            "unit": "ms",
            "extra": "category=workflow, cv=7.8%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "8f517429415ff74453fc09b3b72c43dd67388e56",
          "message": "fix: reject invalid catch declarations before execution (#1096)",
          "timestamp": "2026-10-13T14:48:08Z",
          "url": "https://github.com/dowdiness/js_engine/commit/8f517429415ff74453fc09b3b72c43dd67388e56"
        },
        "date": 1792307256390,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.0713536256000005,
            "unit": "ms",
            "extra": "category=regression, cv=4.9%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.02304107649999988,
            "unit": "ms",
            "extra": "category=regression, cv=39.8%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.1899308652000007,
            "unit": "ms",
            "extra": "category=regression, cv=1.7%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 14009.9398124,
            "unit": "ms",
            "extra": "category=regression, cv=3.6%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 17.038101374997495,
            "unit": "ms",
            "extra": "category=regression, cv=12.4%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0014185322139998893,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.0118829940001595,
            "unit": "ms",
            "extra": "category=component, cv=14.3%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0008358021560000344,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00015764545319998864,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.00002186321481999942,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 19.089062800002285,
            "unit": "ms",
            "extra": "category=component, cv=17.9%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 30.40142001666657,
            "unit": "ms",
            "extra": "category=component, cv=6.1%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 28.485238883332933,
            "unit": "ms",
            "extra": "category=component, cv=9.3%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 18.850739883332672,
            "unit": "ms",
            "extra": "category=component, cv=6.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 58.16230748888824,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 57.48404871111206,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 57.84145602222286,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 60.05998664444454,
            "unit": "ms",
            "extra": "category=component, cv=1.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 23.02633313333305,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 71.21139077777819,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 25.116837488888997,
            "unit": "ms",
            "extra": "category=component, cv=1.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 85.47855135555726,
            "unit": "ms",
            "extra": "category=component, cv=4.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 75.42297260000034,
            "unit": "ms",
            "extra": "category=component, cv=3.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 18.70090546666567,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 18.484066622221796,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 15.350128977774874,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 6.5527155500007215,
            "unit": "ms",
            "extra": "category=component, cv=15.0%, noisy=true"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1034.9589643749969,
            "unit": "ms",
            "extra": "category=component, cv=3.8%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 6.6287695999994565,
            "unit": "ms",
            "extra": "category=component, cv=6.1%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.084039529999718,
            "unit": "ms",
            "extra": "category=component, cv=14.6%, noisy=false"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 5.480419749997964,
            "unit": "ms",
            "extra": "category=component, cv=17.0%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.018276015933333348,
            "unit": "ms",
            "extra": "category=workflow, cv=3.1%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.020946132500000384,
            "unit": "ms",
            "extra": "category=workflow, cv=4.3%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 27.28304020000214,
            "unit": "ms",
            "extra": "category=workflow, cv=15.2%, noisy=true"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 24.77931364999968,
            "unit": "ms",
            "extra": "category=workflow, cv=8.3%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.15341382383333982,
            "unit": "ms",
            "extra": "category=workflow, cv=12.6%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 14.581339829999777,
            "unit": "ms",
            "extra": "category=workflow, cv=6.0%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.37168762533341465,
            "unit": "ms",
            "extra": "category=workflow, cv=6.9%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "8f517429415ff74453fc09b3b72c43dd67388e56",
          "message": "fix: reject invalid catch declarations before execution (#1096)",
          "timestamp": "2026-10-13T14:48:08Z",
          "url": "https://github.com/dowdiness/js_engine/commit/8f517429415ff74453fc09b3b72c43dd67388e56"
        },
        "date": 1792913297693,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.3936308212000006,
            "unit": "ms",
            "extra": "category=regression, cv=8.2%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.029309153099999916,
            "unit": "ms",
            "extra": "category=regression, cv=44.1%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.2529302220000009,
            "unit": "ms",
            "extra": "category=regression, cv=6.9%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 15543.632019999995,
            "unit": "ms",
            "extra": "category=regression, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 19.428863499997533,
            "unit": "ms",
            "extra": "category=regression, cv=11.9%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0017139497240002382,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.282022149999859,
            "unit": "ms",
            "extra": "category=component, cv=11.0%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0010547739570000265,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00018599156959996327,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000026221804760001834,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 22.128469800003224,
            "unit": "ms",
            "extra": "category=component, cv=23.5%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 34.501598366665704,
            "unit": "ms",
            "extra": "category=component, cv=6.2%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 31.852218649999607,
            "unit": "ms",
            "extra": "category=component, cv=9.1%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 21.65380763333475,
            "unit": "ms",
            "extra": "category=component, cv=5.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 73.05523588888852,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 71.47793093333279,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 71.02213077777803,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 71.49536137777743,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 27.70683737777872,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 81.00887493333299,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 28.71589797777641,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 109.06269417777786,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 96.55099966666442,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 21.009265044442788,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 22.428181066667378,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 18.77709891110943,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 6.213203633335071,
            "unit": "ms",
            "extra": "category=component, cv=6.8%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1197.327331999997,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 8.052581250001095,
            "unit": "ms",
            "extra": "category=component, cv=7.1%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.4802111600007626,
            "unit": "ms",
            "extra": "category=component, cv=14.8%, noisy=false"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 6.65843655000499,
            "unit": "ms",
            "extra": "category=component, cv=17.8%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.024353730933329393,
            "unit": "ms",
            "extra": "category=workflow, cv=1.3%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.02675820622500032,
            "unit": "ms",
            "extra": "category=workflow, cv=3.4%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 31.808064100000774,
            "unit": "ms",
            "extra": "category=workflow, cv=15.6%, noisy=true"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 27.001194659999452,
            "unit": "ms",
            "extra": "category=workflow, cv=5.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.18973486599998915,
            "unit": "ms",
            "extra": "category=workflow, cv=15.3%, noisy=true"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 16.15090959999972,
            "unit": "ms",
            "extra": "category=workflow, cv=7.3%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.4696401819999446,
            "unit": "ms",
            "extra": "category=workflow, cv=6.7%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "8f517429415ff74453fc09b3b72c43dd67388e56",
          "message": "fix: reject invalid catch declarations before execution (#1096)",
          "timestamp": "2026-10-13T14:48:08Z",
          "url": "https://github.com/dowdiness/js_engine/commit/8f517429415ff74453fc09b3b72c43dd67388e56"
        },
        "date": 1793523516893,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.6060104827999995,
            "unit": "ms",
            "extra": "category=regression, cv=14.4%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03247773969999972,
            "unit": "ms",
            "extra": "category=regression, cv=32.8%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.2711599507999999,
            "unit": "ms",
            "extra": "category=regression, cv=2.5%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 17143.076866199997,
            "unit": "ms",
            "extra": "category=regression, cv=1.8%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 20.13747599999988,
            "unit": "ms",
            "extra": "category=regression, cv=11.9%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.001795551554000063,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.4808444080002952,
            "unit": "ms",
            "extra": "category=component, cv=7.0%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0011301679379999987,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00021711012760003797,
            "unit": "ms",
            "extra": "category=component, cv=1.8%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000025461519000000558,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 23.448220100003528,
            "unit": "ms",
            "extra": "category=component, cv=20.7%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 34.420894233333335,
            "unit": "ms",
            "extra": "category=component, cv=5.7%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 30.79664573333187,
            "unit": "ms",
            "extra": "category=component, cv=10.3%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 21.641171599999744,
            "unit": "ms",
            "extra": "category=component, cv=5.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 75.0217676222234,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 77.2926603333313,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 76.20055828888825,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 77.30343902222167,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 28.32333953333372,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 80.35168171111212,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 31.271521755556265,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 115.13469755555462,
            "unit": "ms",
            "extra": "category=component, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 97.24682422222233,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 21.73861644444535,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 23.663913288889713,
            "unit": "ms",
            "extra": "category=component, cv=1.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 20.49708968888865,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 7.167714316666144,
            "unit": "ms",
            "extra": "category=component, cv=11.5%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1252.0898227500038,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 8.456653999999496,
            "unit": "ms",
            "extra": "category=component, cv=5.5%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.909524310001289,
            "unit": "ms",
            "extra": "category=component, cv=13.1%, noisy=false"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 7.0990407499994035,
            "unit": "ms",
            "extra": "category=component, cv=18.4%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.024701782200002347,
            "unit": "ms",
            "extra": "category=workflow, cv=1.1%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.02537827980000002,
            "unit": "ms",
            "extra": "category=workflow, cv=3.9%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 30.27938600000052,
            "unit": "ms",
            "extra": "category=workflow, cv=2.8%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 27.80071552000038,
            "unit": "ms",
            "extra": "category=workflow, cv=5.0%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.19861894133332442,
            "unit": "ms",
            "extra": "category=workflow, cv=10.8%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 16.641162429999383,
            "unit": "ms",
            "extra": "category=workflow, cv=5.8%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.4703461253333176,
            "unit": "ms",
            "extra": "category=workflow, cv=9.3%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "8f517429415ff74453fc09b3b72c43dd67388e56",
          "message": "fix: reject invalid catch declarations before execution (#1096)",
          "timestamp": "2026-10-13T14:48:08Z",
          "url": "https://github.com/dowdiness/js_engine/commit/8f517429415ff74453fc09b3b72c43dd67388e56"
        },
        "date": 1794127655717,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 0.8985557532000007,
            "unit": "ms",
            "extra": "category=regression, cv=8.4%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.018217224200000017,
            "unit": "ms",
            "extra": "category=regression, cv=49.4%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.16081455839999975,
            "unit": "ms",
            "extra": "category=regression, cv=1.9%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 12642.061822200001,
            "unit": "ms",
            "extra": "category=regression, cv=2.7%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 13.10884150000129,
            "unit": "ms",
            "extra": "category=regression, cv=3.2%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0015371060879999135,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 0.8817007360000569,
            "unit": "ms",
            "extra": "category=component, cv=12.6%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0010902962770000012,
            "unit": "ms",
            "extra": "category=component, cv=15.8%, noisy=true"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00011793438600001387,
            "unit": "ms",
            "extra": "category=component, cv=52.9%, noisy=true"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000016532798279999114,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 15.910287900001276,
            "unit": "ms",
            "extra": "category=component, cv=24.4%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 26.177458250000928,
            "unit": "ms",
            "extra": "category=component, cv=21.9%, noisy=true"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 22.74016081666705,
            "unit": "ms",
            "extra": "category=component, cv=9.2%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 17.528418650000578,
            "unit": "ms",
            "extra": "category=component, cv=9.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 74.30158842222203,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 73.17468128888964,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 72.69861620000027,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 75.81413746666642,
            "unit": "ms",
            "extra": "category=component, cv=3.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 31.174665444445175,
            "unit": "ms",
            "extra": "category=component, cv=6.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 85.65438380000026,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 27.336613711112623,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 100.40099139999947,
            "unit": "ms",
            "extra": "category=component, cv=2.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 94.47375288888968,
            "unit": "ms",
            "extra": "category=component, cv=1.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 21.391977044443937,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 19.685773177777367,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 17.534115444443884,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 4.414805183333617,
            "unit": "ms",
            "extra": "category=component, cv=9.7%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 837.0292411249975,
            "unit": "ms",
            "extra": "category=component, cv=2.5%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 5.438407749998926,
            "unit": "ms",
            "extra": "category=component, cv=13.2%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 1.8649142599999322,
            "unit": "ms",
            "extra": "category=component, cv=16.7%, noisy=true"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 5.476829149994591,
            "unit": "ms",
            "extra": "category=component, cv=17.6%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.016891055133325672,
            "unit": "ms",
            "extra": "category=workflow, cv=1.2%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.020703976212499406,
            "unit": "ms",
            "extra": "category=workflow, cv=13.0%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 22.454077000005054,
            "unit": "ms",
            "extra": "category=workflow, cv=2.2%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 21.566427630000398,
            "unit": "ms",
            "extra": "category=workflow, cv=6.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.1530066878333358,
            "unit": "ms",
            "extra": "category=workflow, cv=7.8%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 13.47592191999982,
            "unit": "ms",
            "extra": "category=workflow, cv=7.2%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.30784618999999175,
            "unit": "ms",
            "extra": "category=workflow, cv=4.4%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "8f517429415ff74453fc09b3b72c43dd67388e56",
          "message": "fix: reject invalid catch declarations before execution (#1096)",
          "timestamp": "2026-10-13T14:48:08Z",
          "url": "https://github.com/dowdiness/js_engine/commit/8f517429415ff74453fc09b3b72c43dd67388e56"
        },
        "date": 1794733279527,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.0348857396000006,
            "unit": "ms",
            "extra": "category=regression, cv=10.8%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.023176925600000092,
            "unit": "ms",
            "extra": "category=regression, cv=21.3%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.2033668100000001,
            "unit": "ms",
            "extra": "category=regression, cv=2.7%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 15501.116522600001,
            "unit": "ms",
            "extra": "category=regression, cv=0.2%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 17.310313124993627,
            "unit": "ms",
            "extra": "category=regression, cv=11.3%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0021766711979999383,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 0.9797857279999588,
            "unit": "ms",
            "extra": "category=component, cv=4.6%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.00135034916300005,
            "unit": "ms",
            "extra": "category=component, cv=2.8%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00011359567840001543,
            "unit": "ms",
            "extra": "category=component, cv=2.1%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000021308101840001767,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 20.87049779999652,
            "unit": "ms",
            "extra": "category=component, cv=13.2%, noisy=false"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 23.923553766665286,
            "unit": "ms",
            "extra": "category=component, cv=2.2%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 17.536771866666577,
            "unit": "ms",
            "extra": "category=component, cv=2.7%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 15.707183516666799,
            "unit": "ms",
            "extra": "category=component, cv=5.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 96.04374422222351,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 104.11402813333294,
            "unit": "ms",
            "extra": "category=component, cv=2.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 101.53199013333202,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 113.85179382222252,
            "unit": "ms",
            "extra": "category=component, cv=4.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 45.44278657777661,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 118.43807944444383,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 37.00161457777657,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 140.01383326666868,
            "unit": "ms",
            "extra": "category=component, cv=1.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 122.90157015555498,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 30.528024755556064,
            "unit": "ms",
            "extra": "category=component, cv=1.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 28.09655980000001,
            "unit": "ms",
            "extra": "category=component, cv=2.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 24.905805244444245,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 5.801833849998365,
            "unit": "ms",
            "extra": "category=component, cv=7.1%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1153.7050813749993,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 5.961573599999732,
            "unit": "ms",
            "extra": "category=component, cv=4.2%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 1.953650230000494,
            "unit": "ms",
            "extra": "category=component, cv=11.0%, noisy=false"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 5.286833049997222,
            "unit": "ms",
            "extra": "category=component, cv=18.2%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.020357368199996805,
            "unit": "ms",
            "extra": "category=workflow, cv=11.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.02893144868749878,
            "unit": "ms",
            "extra": "category=workflow, cv=1.8%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 23.388656599994285,
            "unit": "ms",
            "extra": "category=workflow, cv=3.8%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 15.73930425999977,
            "unit": "ms",
            "extra": "category=workflow, cv=1.4%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.19253012316667203,
            "unit": "ms",
            "extra": "category=workflow, cv=4.3%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 13.435315770000159,
            "unit": "ms",
            "extra": "category=workflow, cv=4.9%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.43895367133334134,
            "unit": "ms",
            "extra": "category=workflow, cv=8.3%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "8f517429415ff74453fc09b3b72c43dd67388e56",
          "message": "fix: reject invalid catch declarations before execution (#1096)",
          "timestamp": "2026-10-13T14:48:08Z",
          "url": "https://github.com/dowdiness/js_engine/commit/8f517429415ff74453fc09b3b72c43dd67388e56"
        },
        "date": 1795340085305,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.3836243664,
            "unit": "ms",
            "extra": "category=regression, cv=9.2%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03240784439999943,
            "unit": "ms",
            "extra": "category=regression, cv=21.2%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.2871641283999998,
            "unit": "ms",
            "extra": "category=regression, cv=6.4%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 18743.3663402,
            "unit": "ms",
            "extra": "category=regression, cv=0.3%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 22.251259000000573,
            "unit": "ms",
            "extra": "category=regression, cv=14.3%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0025895869139999266,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.3267046600001633,
            "unit": "ms",
            "extra": "category=component, cv=4.5%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0017056050030001503,
            "unit": "ms",
            "extra": "category=component, cv=3.7%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00013223131999993924,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000025124263219999852,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 24.319045500000357,
            "unit": "ms",
            "extra": "category=component, cv=13.4%, noisy=false"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 27.750176049999816,
            "unit": "ms",
            "extra": "category=component, cv=3.6%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 20.417576566667414,
            "unit": "ms",
            "extra": "category=component, cv=2.8%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 19.272200966666666,
            "unit": "ms",
            "extra": "category=component, cv=4.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 116.15780000000116,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 122.34177551111141,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 122.49643177777763,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 129.5798696444441,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 53.73088022222251,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 136.6530752666657,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 44.747137244443486,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 180.06460184444506,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 159.89539071111162,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 36.418978844444624,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 34.81017006666646,
            "unit": "ms",
            "extra": "category=component, cv=1.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 32.35462411111027,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 7.1478572833342096,
            "unit": "ms",
            "extra": "category=component, cv=9.3%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1400.9986405000018,
            "unit": "ms",
            "extra": "category=component, cv=0.2%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 7.465683783333224,
            "unit": "ms",
            "extra": "category=component, cv=5.4%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.4620812700001995,
            "unit": "ms",
            "extra": "category=component, cv=15.4%, noisy=true"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 6.247124249997432,
            "unit": "ms",
            "extra": "category=component, cv=15.1%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.027780553666665216,
            "unit": "ms",
            "extra": "category=workflow, cv=5.8%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.03653585681249933,
            "unit": "ms",
            "extra": "category=workflow, cv=2.2%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 26.42091070000606,
            "unit": "ms",
            "extra": "category=workflow, cv=10.8%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 17.417324639999716,
            "unit": "ms",
            "extra": "category=workflow, cv=2.3%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.26034299250002363,
            "unit": "ms",
            "extra": "category=workflow, cv=5.9%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 15.907543849999783,
            "unit": "ms",
            "extra": "category=workflow, cv=2.6%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.5567760786667348,
            "unit": "ms",
            "extra": "category=workflow, cv=5.5%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "8f517429415ff74453fc09b3b72c43dd67388e56",
          "message": "fix: reject invalid catch declarations before execution (#1096)",
          "timestamp": "2026-10-13T14:48:08Z",
          "url": "https://github.com/dowdiness/js_engine/commit/8f517429415ff74453fc09b3b72c43dd67388e56"
        },
        "date": 1795946607987,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.0349651375999998,
            "unit": "ms",
            "extra": "category=regression, cv=11.1%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.022616708999999992,
            "unit": "ms",
            "extra": "category=regression, cv=17.7%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.20152467039999958,
            "unit": "ms",
            "extra": "category=regression, cv=3.1%, noisy=false"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 15211.218711,
            "unit": "ms",
            "extra": "category=regression, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 16.917662625000958,
            "unit": "ms",
            "extra": "category=regression, cv=4.2%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.002122284563999942,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.0678646940000176,
            "unit": "ms",
            "extra": "category=component, cv=29.3%, noisy=true"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0014211505860000468,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00010917205679998739,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000021328561159999517,
            "unit": "ms",
            "extra": "category=component, cv=2.4%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 19.690047199997935,
            "unit": "ms",
            "extra": "category=component, cv=13.2%, noisy=false"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 23.4399405166662,
            "unit": "ms",
            "extra": "category=component, cv=2.1%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 16.12033224999953,
            "unit": "ms",
            "extra": "category=component, cv=3.2%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 15.406178033333465,
            "unit": "ms",
            "extra": "category=component, cv=5.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 98.303388244444,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 100.30039095555613,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 100.7558409555537,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 107.297453799999,
            "unit": "ms",
            "extra": "category=component, cv=2.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 46.49078215555573,
            "unit": "ms",
            "extra": "category=component, cv=2.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 119.94010366666609,
            "unit": "ms",
            "extra": "category=component, cv=1.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 37.24356017777851,
            "unit": "ms",
            "extra": "category=component, cv=1.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 140.6385995333329,
            "unit": "ms",
            "extra": "category=component, cv=2.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 126.77675482222178,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 29.998861533333542,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 28.863906844443406,
            "unit": "ms",
            "extra": "category=component, cv=1.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 26.999706088889962,
            "unit": "ms",
            "extra": "category=component, cv=3.0%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 5.915209966666589,
            "unit": "ms",
            "extra": "category=component, cv=11.8%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1179.0541711250007,
            "unit": "ms",
            "extra": "category=component, cv=1.5%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 5.952642149999641,
            "unit": "ms",
            "extra": "category=component, cv=4.2%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 1.9575727300002472,
            "unit": "ms",
            "extra": "category=component, cv=14.7%, noisy=false"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 5.2075494000033355,
            "unit": "ms",
            "extra": "category=component, cv=12.4%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.02031563440000173,
            "unit": "ms",
            "extra": "category=workflow, cv=7.2%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.02934960400000055,
            "unit": "ms",
            "extra": "category=workflow, cv=3.1%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 23.29812410000013,
            "unit": "ms",
            "extra": "category=workflow, cv=4.7%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 14.83745469999965,
            "unit": "ms",
            "extra": "category=workflow, cv=2.9%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.1911792641666592,
            "unit": "ms",
            "extra": "category=workflow, cv=6.0%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 12.763327809999172,
            "unit": "ms",
            "extra": "category=workflow, cv=2.2%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.42396060466661584,
            "unit": "ms",
            "extra": "category=workflow, cv=3.0%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "8f517429415ff74453fc09b3b72c43dd67388e56",
          "message": "fix: reject invalid catch declarations before execution (#1096)",
          "timestamp": "2026-10-13T14:48:08Z",
          "url": "https://github.com/dowdiness/js_engine/commit/8f517429415ff74453fc09b3b72c43dd67388e56"
        },
        "date": 1796551575494,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 0.9826185919999998,
            "unit": "ms",
            "extra": "category=regression, cv=16.9%, noisy=true"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.019734107799999994,
            "unit": "ms",
            "extra": "category=regression, cv=33.0%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.15948288520000004,
            "unit": "ms",
            "extra": "category=regression, cv=15.1%, noisy=true"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 12370.578493200004,
            "unit": "ms",
            "extra": "category=regression, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 15.517410624999684,
            "unit": "ms",
            "extra": "category=regression, cv=10.9%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0015505090739998551,
            "unit": "ms",
            "extra": "category=component, cv=3.1%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 0.9422591540000574,
            "unit": "ms",
            "extra": "category=component, cv=18.5%, noisy=true"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.001035166511000003,
            "unit": "ms",
            "extra": "category=component, cv=4.1%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00008094101279999596,
            "unit": "ms",
            "extra": "category=component, cv=13.6%, noisy=false"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000014181908820001989,
            "unit": "ms",
            "extra": "category=component, cv=5.8%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 17.97877580000204,
            "unit": "ms",
            "extra": "category=component, cv=18.1%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 22.358662083333666,
            "unit": "ms",
            "extra": "category=component, cv=6.2%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 15.800152466666864,
            "unit": "ms",
            "extra": "category=component, cv=5.0%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 12.852149083333401,
            "unit": "ms",
            "extra": "category=component, cv=6.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 70.03429826666704,
            "unit": "ms",
            "extra": "category=component, cv=2.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 66.94801262222238,
            "unit": "ms",
            "extra": "category=component, cv=2.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 66.32685604444542,
            "unit": "ms",
            "extra": "category=component, cv=2.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 76.47709275555616,
            "unit": "ms",
            "extra": "category=component, cv=2.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 28.505329599999502,
            "unit": "ms",
            "extra": "category=component, cv=2.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 82.23294235555642,
            "unit": "ms",
            "extra": "category=component, cv=3.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 26.056361066666437,
            "unit": "ms",
            "extra": "category=component, cv=3.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 95.50651464444495,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 83.33532162222222,
            "unit": "ms",
            "extra": "category=component, cv=1.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 20.77210726666704,
            "unit": "ms",
            "extra": "category=component, cv=2.0%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 20.246830422224267,
            "unit": "ms",
            "extra": "category=component, cv=4.4%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 18.836573000000012,
            "unit": "ms",
            "extra": "category=component, cv=7.0%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 5.792080716667502,
            "unit": "ms",
            "extra": "category=component, cv=20.9%, noisy=true"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 906.5754528750003,
            "unit": "ms",
            "extra": "category=component, cv=3.3%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 5.77026308333346,
            "unit": "ms",
            "extra": "category=component, cv=15.2%, noisy=true"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 1.7887982100006774,
            "unit": "ms",
            "extra": "category=component, cv=15.3%, noisy=true"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 5.238143549996312,
            "unit": "ms",
            "extra": "category=component, cv=29.0%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.01683378733333666,
            "unit": "ms",
            "extra": "category=workflow, cv=17.9%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.020212331699999413,
            "unit": "ms",
            "extra": "category=workflow, cv=4.6%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 23.667059700001847,
            "unit": "ms",
            "extra": "category=workflow, cv=11.4%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 14.712115350000094,
            "unit": "ms",
            "extra": "category=workflow, cv=7.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.15543552999998309,
            "unit": "ms",
            "extra": "category=workflow, cv=14.5%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 12.078664930000087,
            "unit": "ms",
            "extra": "category=workflow, cv=8.1%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.3131157819999499,
            "unit": "ms",
            "extra": "category=workflow, cv=9.5%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "github-actions[bot]",
            "username": "github-actions[bot]",
            "email": "41898282+github-actions[bot]@users.noreply.github.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "6a27216f5454ead3a2b88c2ac0024c4d5d744992",
          "message": "Release for v0.10.0 (#1040)\n\n* release: prepare for the next release\n\n* release: bump next version to v0.10.0\n\n* docs(changelog): prepare v0.10.0 release notes\n\n---------\n\nCo-authored-by: github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>\nCo-authored-by: Koji Ishimoto <koji.ishimoto@gmail.com>",
          "timestamp": "2026-12-13T14:55:45Z",
          "url": "https://github.com/dowdiness/js_engine/commit/6a27216f5454ead3a2b88c2ac0024c4d5d744992"
        },
        "date": 1797176790130,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.5426785631999993,
            "unit": "ms",
            "extra": "category=regression, cv=11.0%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.03701489369999953,
            "unit": "ms",
            "extra": "category=regression, cv=36.9%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.31936023559999926,
            "unit": "ms",
            "extra": "category=regression, cv=16.7%, noisy=true"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 5944.803012599999,
            "unit": "ms",
            "extra": "category=regression, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 48.459778250001364,
            "unit": "ms",
            "extra": "category=regression, cv=6.4%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0030839622239999874,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.324522896000024,
            "unit": "ms",
            "extra": "category=component, cv=3.7%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0017697157199999996,
            "unit": "ms",
            "extra": "category=component, cv=3.5%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.000018387070399997167,
            "unit": "ms",
            "extra": "category=component, cv=21.7%, noisy=true"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.000025416078739999792,
            "unit": "ms",
            "extra": "category=component, cv=3.4%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 17.38280500000037,
            "unit": "ms",
            "extra": "category=component, cv=19.7%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 21.269252983333477,
            "unit": "ms",
            "extra": "category=component, cv=8.1%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 18.113755166666913,
            "unit": "ms",
            "extra": "category=component, cv=5.4%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 17.985017366666455,
            "unit": "ms",
            "extra": "category=component, cv=3.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 106.51345411111089,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 112.90009095555577,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 113.97064491111152,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 121.07283006666597,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 51.69783600000018,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 124.10031677777815,
            "unit": "ms",
            "extra": "category=component, cv=0.5%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 42.604387044444515,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 177.26599277777748,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 149.0594803333334,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 33.32812533333361,
            "unit": "ms",
            "extra": "category=component, cv=1.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 30.982147888890008,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 30.603004288889096,
            "unit": "ms",
            "extra": "category=component, cv=0.4%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 7.058058199999989,
            "unit": "ms",
            "extra": "category=component, cv=15.6%, noisy=true"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 2517.01978875,
            "unit": "ms",
            "extra": "category=component, cv=1.0%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 8.770805616668563,
            "unit": "ms",
            "extra": "category=component, cv=5.1%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 3.160064979999443,
            "unit": "ms",
            "extra": "category=component, cv=12.3%, noisy=false"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 7.976365149997582,
            "unit": "ms",
            "extra": "category=component, cv=26.8%, noisy=true"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.029227906533328744,
            "unit": "ms",
            "extra": "category=workflow, cv=5.8%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.041391074049999955,
            "unit": "ms",
            "extra": "category=workflow, cv=2.1%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 25.980311000000803,
            "unit": "ms",
            "extra": "category=workflow, cv=11.2%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 15.87696815000061,
            "unit": "ms",
            "extra": "category=workflow, cv=1.0%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.2547945113333408,
            "unit": "ms",
            "extra": "category=workflow, cv=5.6%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 15.21513454,
            "unit": "ms",
            "extra": "category=workflow, cv=2.8%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.5989553246666327,
            "unit": "ms",
            "extra": "category=workflow, cv=3.1%, noisy=false"
          }
        ]
      },
      {
        "commit": {
          "author": {
            "name": "Ishimoto Koji",
            "username": "dowdiness",
            "email": "koji.ishimoto@gmail.com"
          },
          "committer": {
            "name": "GitHub",
            "username": "web-flow",
            "email": "noreply@github.com"
          },
          "id": "7390f044ae81f9901dc4c2787f97990b943e2436",
          "message": "bench(embedding): measure startup, interop, memory and deployment footprint (#1148)\n\n* bench(embedding): measure startup, interop, memory and deployment footprint\n\nCloses #1137\n\n* refactor(bench): isolate wbtest fixtures, use minimal.mbtx + --output-json, and generate Markdown from JSON\n\n* refactor(bench): deduplicate Hono fixture, unify probes, and split report renderer\n\n* refactor(bench): unify all embedding benchmarks in external_consumer and refresh 4-target report\n\n---------\n\nCo-authored-by: github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>",
          "timestamp": "2026-12-19T08:15:52Z",
          "url": "https://github.com/dowdiness/js_engine/commit/7390f044ae81f9901dc4c2787f97990b943e2436"
        },
        "date": 1797752878986,
        "tool": "customSmallerIsBetter",
        "benches": [
          {
            "name": "startup/startup/tiny_program",
            "value": 1.2711364399999994,
            "unit": "ms",
            "extra": "category=regression, cv=12.3%, noisy=false"
          },
          {
            "name": "frontend/lexer/small",
            "value": 0.027293096599999966,
            "unit": "ms",
            "extra": "category=regression, cv=23.7%, noisy=true"
          },
          {
            "name": "frontend/lexer/large",
            "value": 0.24686238680000133,
            "unit": "ms",
            "extra": "category=regression, cv=18.5%, noisy=true"
          },
          {
            "name": "execution/exec/fibonacci_30",
            "value": 4990.3197666,
            "unit": "ms",
            "extra": "category=regression, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/exec/property_chain",
            "value": 38.202446000001146,
            "unit": "ms",
            "extra": "category=regression, cv=3.7%, noisy=false"
          },
          {
            "name": "frontend/startup/phase/parse_tiny",
            "value": 0.0027913535560000606,
            "unit": "ms",
            "extra": "category=component, cv=1.4%, noisy=false"
          },
          {
            "name": "startup/startup/phase/new_interpreter",
            "value": 1.1956600420000028,
            "unit": "ms",
            "extra": "category=component, cv=6.0%, noisy=false"
          },
          {
            "name": "execution/startup/phase/execute_preparsed_tiny",
            "value": 0.0015791744040000047,
            "unit": "ms",
            "extra": "category=component, cv=1.6%, noisy=false"
          },
          {
            "name": "startup/startup/phase/event_loop_drain_empty",
            "value": 0.00001821312839999446,
            "unit": "ms",
            "extra": "category=component, cv=18.9%, noisy=true"
          },
          {
            "name": "execution/startup/phase/result_stringify_output",
            "value": 0.00002082243616000022,
            "unit": "ms",
            "extra": "category=component, cv=1.9%, noisy=false"
          },
          {
            "name": "execution/exec/array_map_filter",
            "value": 15.454782699999488,
            "unit": "ms",
            "extra": "category=component, cv=23.0%, noisy=true"
          },
          {
            "name": "execution/exec/closure_factory",
            "value": 17.053462383333194,
            "unit": "ms",
            "extra": "category=component, cv=5.7%, noisy=false"
          },
          {
            "name": "execution/baseline/closure_legacy/closure_factory",
            "value": 14.168985333333453,
            "unit": "ms",
            "extra": "category=component, cv=4.1%, noisy=false"
          },
          {
            "name": "execution/baseline/bytecode/closure_factory",
            "value": 14.977332383333243,
            "unit": "ms",
            "extra": "category=component, cv=3.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/dispatch_stack",
            "value": 87.94231886666708,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/local_access",
            "value": 95.17501360000026,
            "unit": "ms",
            "extra": "category=component, cv=1.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/env_access",
            "value": 95.9216401777783,
            "unit": "ms",
            "extra": "category=component, cv=1.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/captured_access",
            "value": 99.38075253333338,
            "unit": "ms",
            "extra": "category=component, cv=1.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call_control",
            "value": 41.44743817777846,
            "unit": "ms",
            "extra": "category=component, cv=1.1%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/plain_call",
            "value": 107.37572411111064,
            "unit": "ms",
            "extra": "category=component, cv=0.6%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/runtime_helpers",
            "value": 34.87649399999969,
            "unit": "ms",
            "extra": "category=component, cv=1.2%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_get",
            "value": 144.05153293333356,
            "unit": "ms",
            "extra": "category=component, cv=0.8%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/property_set",
            "value": 118.89728308888927,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/method_call",
            "value": 27.209670066667602,
            "unit": "ms",
            "extra": "category=component, cv=3.3%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/object_literal",
            "value": 22.665131866666748,
            "unit": "ms",
            "extra": "category=component, cv=0.9%, noisy=false"
          },
          {
            "name": "execution/isolate/bytecode/array_literal",
            "value": 23.354268111111335,
            "unit": "ms",
            "extra": "category=component, cv=1.5%, noisy=false"
          },
          {
            "name": "execution/exec/for_of",
            "value": 5.9876569333326195,
            "unit": "ms",
            "extra": "category=component, cv=11.9%, noisy=false"
          },
          {
            "name": "execution/exec/arithmetic_loop",
            "value": 1956.2583402499986,
            "unit": "ms",
            "extra": "category=component, cv=0.7%, noisy=false"
          },
          {
            "name": "execution/exec/object_construction",
            "value": 7.388841783332465,
            "unit": "ms",
            "extra": "category=component, cv=4.4%, noisy=false"
          },
          {
            "name": "execution/exec/string_ops",
            "value": 2.86886471000049,
            "unit": "ms",
            "extra": "category=component, cv=12.0%, noisy=false"
          },
          {
            "name": "execution/regexp/retained_matcher",
            "value": 7.125618050000048,
            "unit": "ms",
            "extra": "category=component, cv=13.4%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/lex",
            "value": 0.02213505706666329,
            "unit": "ms",
            "extra": "category=workflow, cv=1.7%, noisy=false"
          },
          {
            "name": "frontend/pipeline/exec/parse",
            "value": 0.03250662703749986,
            "unit": "ms",
            "extra": "category=workflow, cv=3.5%, noisy=false"
          },
          {
            "name": "execution/pipeline/exec/evaluate",
            "value": 21.03241750000161,
            "unit": "ms",
            "extra": "category=workflow, cv=9.0%, noisy=false"
          },
          {
            "name": "execution/pipeline/closure_legacy/evaluate",
            "value": 13.536553729999577,
            "unit": "ms",
            "extra": "category=workflow, cv=2.6%, noisy=false"
          },
          {
            "name": "frontend/pipeline/bytecode/compile",
            "value": 0.21957756583331983,
            "unit": "ms",
            "extra": "category=workflow, cv=5.3%, noisy=false"
          },
          {
            "name": "execution/pipeline/bytecode/evaluate",
            "value": 11.710820530001076,
            "unit": "ms",
            "extra": "category=workflow, cv=4.3%, noisy=false"
          },
          {
            "name": "frontend/pipeline/parse_heavy",
            "value": 0.4991875626667169,
            "unit": "ms",
            "extra": "category=workflow, cv=2.8%, noisy=false"
          }
        ]
      }
    ]
  }
}