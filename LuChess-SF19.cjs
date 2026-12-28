// LuChess 1.1 • local Stockfish 19 companion for Android (Termux), Linux or desktop.
// npm install --ignore-scripts stockfish@19.0.2 chess.js@1.4.0
// node LuChess-SF19.cjs
// Engine is installed separately: https://github.com/nmrugg/stockfish.js (GPLv3).
'use strict';
const http = require('node:http');
const { spawn } = require('node:child_process');
const { join, dirname } = require('node:path');
const { createInterface } = require('node:readline');
const { Chess } = require('chess.js');
const engine = join(dirname(require.resolve('stockfish')), 'bin', 'stockfish-19-single.js');
let active, waiting, ready = false, verified = false;
const sf = spawn(process.execPath, [engine], { stdio: ['pipe', 'pipe', 'inherit'] });
const send = cmd => sf.stdin.write(cmd + '\n');
const finish = (res, code, body = '') => {
  if (!res || res.destroyed || res.writableEnded) return;
  res.writeHead(code, { 'Content-Type': 'text/plain', 'Cache-Control': 'no-store' });
  res.end(body);
};
function run() {
  if (!ready || active || !waiting) return;
  active = waiting;
  waiting = null;
  const { fen, depth, ms } = active;
  send('position fen '+fen);
  send('go depth '+depth+' movetime '+ms);
  active.timeout = setTimeout(() => send('stop'), ms+300);
}
createInterface({input: sf.stdout}).on('line', line => {
  if (/^id name Stockfish 19(?:\s|$)/.test(line)) verified = true;
  if (line === 'uciok') {
    if (!verified) throw Error('Expected Stockfish 19');
    send('setoption name Hash value 32');
    send('isready');
  }
  if (line === 'readyok') {
    ready = true;
    console.log('Stockfish 19 ready • 127.0.0.1:19745');
    run();
  }
  if (!active) return;
  const m = line.match(/^info depth (\d+) .*?score (cp|mate) (-?\d+) nodes (\d+) .*? pv (.+)$/);
  if (m) {
    const [,d,unit,val,nodes,pv] = m;
    const moves = pv.trim().split(/\s+/).slice(0,45);
    active.lines.set(moves[0], [d,unit,val,nodes,moves.join(' ')].join('|'));
  }
  if (line.startsWith('bestmove ')) {
    const best = line.split(' ')[1], result = active.lines.get(best);
    clearTimeout(active.timeout);
    finish(active.res, result ? 200 : 503, result ? 'SF19|'+active.id+'|'+result : '');
    active = null;
    run();
  }
});
sf.on('exit', () => process.exit(1));
send('uci');
const server = http.createServer({maxHeaderSize:4096, requestTimeout:5000}, (req,res) => {
  if (req.headers.origin || req.headers.host !== '127.0.0.1:19745') return finish(res,403);
  if (req.method==='GET' && req.url==='/health') return finish(res, ready?200:503,ready?'Stockfish 19':'starting');
  if (req.method!=='POST' || req.url!=='/analyse' || req.headers['x-luchess']!=='1') return finish(res,403);
  let body='';
  req.on('data', chunk => {
    if (body.length<=256) body+=chunk;
    if (body.length>256) finish(res,413);
  });
  req.on('end', () => {
    if (!ready) return finish(res,503);
    const m=body.match(/^(\d{1,12})\|(\d{2,4})\|(\d{1,2})\|([prnbqkPRNBQK1-8/]+ [wb] [KQkq-]+ [a-h36-]+ \d{1,6} \d{1,7})$/);
    if (!m || body.length>256) return finish(res,400);
    const [,id,ms,depth,fen]=m;
    if (+ms<50 || +ms>5000 || +depth<1 || +depth>45) return finish(res,400);
    try {
      const board=new Chess(fen);
      if (board.isGameOver() || board.isAttacked(board.findPiece({type:'k',color:board.turn()==='w'?'b':'w'})[0],board.turn())) return finish(res,422);
    } catch { return finish(res,400); }
    if (waiting) finish(waiting.res,409);
    waiting={res,fen,id,ms:+ms,depth:+depth,lines:new Map()};
    if (active) { finish(active.res,409); send('stop'); }
    run();
  });
});
server.listen(19745,'127.0.0.1');
