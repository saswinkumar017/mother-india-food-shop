import { readFileSync } from "node:fs";

const dir = process.argv[2] ?? "C:/Users/aswin-kumar-s/AppData/Local/Temp/opencode/mifs-menu-xlsx";
const sstXml = readFileSync(`${dir}/xl/sharedStrings.xml`, "utf8");
const strings = [...sstXml.matchAll(/<si><t[^>]*>(.*?)<\/t><\/si>/g)].map((m) => m[1]);
const sheet = readFileSync(`${dir}/xl/worksheets/sheet1.xml`, "utf8");

for (const row of sheet.matchAll(/<row[^>]*>(.*?)<\/row>/g)) {
  const cells = [];
  for (const cell of row[1].matchAll(/<c ([^>]*)><v>([^<]*)<\/v><\/c>/g)) {
    const value = cell[1].includes('t="s"') ? strings[Number(cell[2])] : cell[2];
    cells.push(value);
  }
  if (cells.length) console.log(cells.join(" | "));
}
