import type { ArticleTable as Table } from "@/config/articles";

export function ArticleTable({ caption, columns, rows }: Table) {
  return (
    <div className="mt-6 overflow-x-auto rounded-[10px] border">
      <table className="w-full min-w-[36rem] border-collapse text-left text-sm">
        <caption className="sr-only">{caption}</caption>
        <thead className="bg-white">
          <tr>
            {columns.map((column, index) => (
              <th key={index} scope="col" className="border-b px-4 py-3 font-semibold">
                {column}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.map(([first, ...cells]) => (
            <tr key={first} className="border-b last:border-b-0 align-top">
              <th scope="row" className="px-4 py-3 font-medium">
                {first}
              </th>
              {cells.map((cell, index) => (
                <td key={index} className="px-4 py-3 text-muted-foreground">
                  {cell}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
