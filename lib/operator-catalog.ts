// Read-only operator catalogue. The bearer token stays in the Worker secret store.
export async function operatorCatalog(request: Request, token?: string): Promise<Response> {
  const reply = (body: unknown, status = 200) => Response.json(body, {
    status, headers: { 'Cache-Control': 'private, no-store' }
  });
  if (request.method !== 'GET') return reply({error:'Только GET'},405);
  if (!token?.trim()) return reply({error:'Не задан APSUA_OPERATOR_TOKEN'},503);
  const {pathname, searchParams: query} = new URL(request.url);
  const action = pathname.slice('/api/admin/operator/'.length);
  if (!['excursions','price-groups','tariff'].includes(action)) return reply({error:'Нет такого метода'},404);
  const target = new URL('https://service.apsuatur.ru:8080/api/' + action);
  if (action !== 'price-groups') {
    const date = query.get('date') || '';
    if (!/^\d{4}-\d\d-\d\d$/.test(date) || !Number.isFinite(Date.parse(date)) ||
        new Date(date).toISOString().slice(0,10) !== date) return reply({error:'Проверьте дату'},400);
    target.searchParams.set('date',date);
  }
  if (action === 'tariff') {
    for (const key of ['exc_id','group_id']) {
      const id = query.get(key) || '';
      if (!/^[1-9]\d{0,9}$/.test(id)) return reply({error:'Проверьте ' + key},400);
      target.searchParams.set(key,id);
    }
  }
  if (action === 'excursions' && query.has('time')) {
    const time = query.get('time') || '';
    if (!['morning','afternoon','extra','minivan'].includes(time)) return reply({error:'Проверьте время'},400);
    target.searchParams.set('time',time);
  }
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 12000);
  try {
    const response = await fetch(target.href, {
      headers: { Authorization: 'Bearer ' + token.trim(), Accept: 'application/json' },
      redirect: 'error', signal: controller.signal
    });
    if (!response.ok) return reply({error:'Ошибка API оператора', upstreamStatus:response.status},502);
    const data: unknown = await response.json();
    if (!data || typeof data !== 'object' || (action !== 'tariff' && !Array.isArray(data)))
      return reply({error:'Неизвестный формат ответа'},502);
    return reply(data);
  } catch {
    return reply({error:'Не удалось получить ответ API оператора'},502);
  } finally {
    clearTimeout(timer);
  }
}
