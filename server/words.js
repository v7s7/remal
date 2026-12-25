// The word filter for names that strangers see: insults and sexual words in Arabic and English. It only catches the
// usual ones and the usual tricks (spaces, dots, long letters, digits for letters). The rest is what reports are for.

/** Never part of a normal name, so they count inside a longer word too. */
const anywhere = 'شرموط شرموطه شراميط شرمط قحبه قحاب كحبه عاهره منيوك منيوج متناك منايك ديوث مخنث خنيث طيز كسمك كسامك كساختك خنزير '
  + 'fuck fuk motherf bitch pussy asshole bastard whore nigger nigga faggot dildo vagina porno kosomak kosomk sharmout sharmut sharmot sharmoot 9a7ba k7ba ga7ba gahba qahba';

/** Part of normal names (Zubair, Al-Hassani, Essex), so they count only when they stand alone. */
const alone = 'كس كسك كسم كسي زب زبي زبك زبر نيك انيك انيكك ينيك منيك نياك خول خولات لوطي عرص معرص قواد ديوس عير عيري ايري زاني زانيه '
  + 'سكس سكسي شاذ شواذ احا خرا كلب كلبه ابنكلب ابنالكلب ولدالكلب بنتالكلب حمار حيوان حقير سافل سافله نذل واطي وسخ قذر نجس غبي غبيه زباله ملعون يلعن '
  + 'shit shitty bullshit ass arse dick cock cunt slut sex sexy sexo penis anal boob boobs tits cum rape rapist porn wanker fag twat idiot stupid '
  + 'kos kus kuss koss zeb zebi zobi zob zby teez 6eez 6iz neek nayek manyak manyook khawal 5awal 3ars m3ars a7a kalb kelb 7mar hmar 7ayawan khara 5ara';

/** One way of writing for all: no vowel signs, one Alef, one Yeh, Gulf and Persian letters, Arabic digits, wide letters. */
export const plain = (name) => name.normalize('NFKD').toLowerCase().replace(/[\p{M}\u0640\u0621]/gu, '')
  .replace(/[\u0660-\u0669\u06f0-\u06f9]/g, (d) => d.charCodeAt(0) & 15)
  .replace(/[ىیېئ]/g, 'ي').replace(/[ةہھە]/g, 'ه').replace(/[کچ]/g, 'ك').replace(/گ/g, 'ق').replace(/پ/g, 'ب').replace(/ڤ/g, 'ف').replace(/ٱ/g, 'ا')
  .replace(/@/g, 'a').replace(/\$/g, 's').replace(/!/g, 'i').replace(/[^\p{L}\d]+/gu, ' ').trim();

const digits = { a: 4, e: 3, i: 1, l: 1, o: 0, s: 5, t: 7, b: 8, g: 9, ا: 1, ي: 1, ه: 5, و: 9 };
/** Every letter may be long, or be the digit that looks like it. */
const letters = (word, between) => [...word].map((c) => (c in digits ? `[${c}${digits[c]}]+` : `${c}+`)).join(between);
const all = (words, between) => words.split(' ').map((w) => letters(w, between)).join('|');
const inside = new RegExp(all(anywhere, ''), 'gu');
/** Spread over several words it counts only from the start of one to the end of one: "Donia Karim" is a name. */
const spread = new RegExp(`(?<![^ ])(?:ي+ا+ ?)?(?:ا+ل+ ?)?(?:${all(`${anywhere} ${alone}`, ' ?')})(?![^ ])`, 'gu');

export function rude(name) {
  const text = plain(name);
  // mostly digits is no word, whatever they look like
  const word = (m) => m[0].replace(/[ \d]/g, '').length * 2 >= m[0].replace(/ /g, '').length;
  return [inside, spread].some((words) => [...text.matchAll(words)].some(word));
}
