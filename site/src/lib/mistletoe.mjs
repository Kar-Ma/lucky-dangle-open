// Each kiss belongs to its current charm. Re-selecting a charm removes its layer.
export function blowKiss(host, reduced) {
  host.querySelector('[data-kiss]')?.remove();
  const lips = document.createElementNS('http://www.w3.org/2000/svg', 'path');
  lips.dataset.kiss = '';
  lips.setAttribute('fill', '#b52f51');
  lips.setAttribute('stroke', '#f6b8bd');
  lips.setAttribute('stroke-width', '.55');
  lips.setAttribute('d','M-7 0 Q-2 -4 0 -2 Q2 -4 7 -1 Q2 1 0 0 Q-3 1 -7 0Z M-6 1 Q0 2 6 0 Q1 7 -6 1Z');
  host.append(lips);
  const poses = [[0,59,0],[12,45,1],[29,16,1],[34,-19,0]].map(([x,y,opacity]) => ({
    transform: 'translate('+(reduced ? 25 : x)+'px,'+(reduced ? 12 : y)+'px) rotate(-12deg)', opacity
  }));
  const flight = lips.animate(poses,{duration: reduced ? 600 : 1800,fill:'both'});
  flight.onfinish = () => lips.remove();
}
