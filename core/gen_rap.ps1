param([Parameter(Mandatory=$true)][string]$Job)
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$j = Get-Content -LiteralPath $Job -Raw -Encoding UTF8 | ConvertFrom-Json

$cs = @'
using System;
using System.IO;
using System.Reflection;
using System.Runtime.Serialization.Formatters.Binary;

public class RapGenCore
{
    static Assembly asm;
    static Type tOval, tRect, tPara, tLoop, tIf, tKind, tRK, tLog;
    static FieldInfo fSucc;
    static MethodInfo mSetParent;
    static string[] L;
    static int pos;

    public static string Build(string exePath, string outPath, string[] dsl)
    {
        asm = Assembly.LoadFrom(exePath);
        tOval = asm.GetType("raptor.Oval", true);
        tRect = asm.GetType("raptor.Rectangle", true);
        tPara = asm.GetType("raptor.Parallelogram", true);
        tLoop = asm.GetType("raptor.Loop", true);
        tIf   = asm.GetType("raptor.IF_Control", true);
        tKind = asm.GetType("raptor.Subchart_Kinds", true);
        tRK   = asm.GetType("raptor.Rectangle+Kind_Of", true);
        tLog  = asm.GetType("raptor.logging_info", true);
        fSucc = asm.GetType("raptor.Component", true).GetField("Successor");
        mSetParent = asm.GetType("raptor.Component", true).GetMethod("set_parent_info");

        L = dsl; pos = 0;
        object body = ParseSeq();

        object start = OVal("Start");
        object end = OVal("End");
        if (body != null) { fSucc.SetValue(start, body); fSucc.SetValue(TailOf(start), end); }
        else { fSucc.SetValue(start, end); }

        object log = Activator.CreateInstance(tLog);
        object kind = Enum.Parse(tKind, "Subchart");
        BinaryFormatter bf = new BinaryFormatter();
        using (FileStream fs = File.Create(outPath))
        {
            bf.Serialize(fs, 17);
            bf.Serialize(fs, false);
            bf.Serialize(fs, 1);
            bf.Serialize(fs, "main");
            bf.Serialize(fs, kind);
            bf.Serialize(fs, start);
            bf.Serialize(fs, new byte[] { 0 });
            bf.Serialize(fs, log);
            bf.Serialize(fs, false);
            bf.Serialize(fs, Guid.NewGuid());
        }
        return "OK";
    }

    static object TailOf(object head)
    {
        object c = head;
        while (true) { object n = fSucc.GetValue(c); if (n == null) return c; c = n; }
    }

    static object ParseSeq()
    {
        object head = null, tail = null;
        while (pos < L.Length)
        {
            string line = L[pos].Trim();
            if (line.Length == 0) { pos++; continue; }
            if (line == "X" || line == "E") return head;
            pos++;
            object sym = null;
            if (line.StartsWith("A ")) sym = Rect(line.Substring(2));
            else if (line.StartsWith("I ")) sym = Para(true, line.Substring(2));
            else if (line.StartsWith("O ")) sym = Para(false, line.Substring(2));
            else if (line.StartsWith("F ")) sym = MakeIf(line.Substring(2));
            else if (line.StartsWith("L ")) sym = MakeLoop(line.Substring(2));
            else throw new Exception("bad dsl line: " + line);

            if (head == null) { head = sym; tail = sym; }
            else { fSucc.SetValue(tail, sym); tail = sym; }
        }
        return head;
    }

    static object MakeIf(string cond)
    {
        object c = Activator.CreateInstance(tIf, new object[] { 60, 90, "IF_Control" });
        SetText(c, cond);
        object yes = ParseSeq();
        tIf.GetProperty("left_Child").SetValue(c, yes, null);
        if (yes != null) mSetParent.Invoke(yes, new object[] { true, false, false, c });
        if (pos < L.Length && L[pos].Trim() == "E")
        {
            pos++;
            object no = ParseSeq();
            tIf.GetProperty("right_Child").SetValue(c, no, null);
            if (no != null) mSetParent.Invoke(no, new object[] { true, false, false, c });
        }
        if (pos < L.Length && L[pos].Trim() == "X") pos++;
        return c;
    }

    static object MakeLoop(string cond)
    {
        object c = Activator.CreateInstance(tLoop, new object[] { 60, 90, "Loop" });
        SetText(c, cond);
        tLoop.GetField("LP", BindingFlags.NonPublic | BindingFlags.Instance).SetValue(c, "Loop");
        object body = ParseSeq();
        tLoop.GetProperty("after_Child").SetValue(c, body, null);
        if (body != null) mSetParent.Invoke(body, new object[] { true, false, true, c });
        if (pos < L.Length && L[pos].Trim() == "X") pos++;
        return c;
    }

    static object OVal(string s)
    {
        object o = Activator.CreateInstance(tOval, new object[] { 60, 90, "Oval" });
        SetText(o, s); return o;
    }
    static object Rect(string s)
    {
        object k = Enum.Parse(tRK, "Assignment");
        object o = Activator.CreateInstance(tRect, new object[] { 60, 90, "Rectangle", k });
        SetText(o, s); return o;
    }
    static object Para(bool isInput, string s)
    {
        object o = Activator.CreateInstance(tPara, new object[] { 60, 90, "Parallelogram", isInput });
        SetText(o, s); return o;
    }
    static void SetText(object o, string s)
    {
        o.GetType().GetProperty("Text").SetValue(o, s, null);
    }
}
'@

try {
    Add-Type -TypeDefinition $cs -Language CSharp
    $dsl = @()
    if ($j.dsl) { $dsl = [string[]]$j.dsl }
    if ($dsl.Length -eq 0) { throw "dsl is empty" }
    $r = [RapGenCore]::Build($j.exe, $j.out, $dsl)
    $res = [pscustomobject]@{ ok = $true; path = [string]$j.out; bytes = (Get-Item -LiteralPath $j.out).Length }
    $resultPath = $Job + ".result"
    [System.IO.File]::WriteAllText($resultPath, ($res | ConvertTo-Json -Compress), (New-Object System.Text.UTF8Encoding($false)))
    Write-Output "DONE"
}
catch {
    $msg = $_.Exception.Message
    if ($_.Exception.InnerException) { $msg = $_.Exception.InnerException.Message }
    $res = [pscustomobject]@{ ok = $false; error = [string]$msg }
    $resultPath = $Job + ".result"
    [System.IO.File]::WriteAllText($resultPath, ($res | ConvertTo-Json -Compress), (New-Object System.Text.UTF8Encoding($false)))
    Write-Output "DONE"
}
