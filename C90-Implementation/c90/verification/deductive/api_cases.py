"""Postcondition proof cuts at the three externally visible returns."""
import add

def expand(text):
    sizes,ready = add.PROFILE.split("    predicate ready{L}(ch_ctx *c) =")
    literal=sizes.split("ch_sizes *s) =")[1].strip().removesuffix(";")
    sizes=literal.replace("p ==","c->profile ==").replace("s->","c->sizes.")
    expr=ready.split("*/")[0].strip().removesuffix(";")
    expr=expr.replace("good_sizes(c->profile,&c->sizes)","("+sizes+")")
    start=text.index("/*@ predicate good_sizes")
    # Leave declaration unchanged. Replace the applications only.
    old=text.count("ready(c)")
    add.check(old>12 and "good_sizes" not in expr,"API predicate expansion")
    return text.replace("ready(c)","("+expr+")")

def cases(text):
    at=text.index("int ch_encaps(")
    ins=text.rindex("/*@",0,at)
    stmt="    return CH_RETRY*(1-found) + CH_INTERNAL*found*(1-ok);"
    add.check(text.count(stmt)==1,"encapsulation return")
    tree=add.split_values([("found",0,1),("ok",0,1)],stmt)
    tree=tree.replace("== 0U","== 0").replace("== 1U","== 1")
    add.check(tree.count(stmt)==7,"status split")
    helper=r"""/*@ requires 0 <= found <= 1 && 0 <= ok <= 1;
    assigns \nothing;
    ensures CH_RETRY <= \result <= CH_OK; */
static int status_ch_encaps(int found, int ok)
{
"""+tree+"\n}\n\n"
    call="    return status_ch_encaps(found, ok);"
    result=text[:ins]+helper+text[ins:].replace(stmt,call)
    add.check(result.replace(helper,"").replace(call,stmt)==text,"status cut")
    return result
